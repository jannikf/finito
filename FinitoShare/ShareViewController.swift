import CloudKit
import LinkPresentation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The share sheet's "Finito": what was shared becomes a task, its title ready to edit, added
/// to the end of Today.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        model.add = { [weak self] title in self?.add(title) }
        model.cancel = { [weak self] in
            self?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
        }
        let host = UIHostingController(rootView: ShareCard().environment(model))
        host.view.backgroundColor = .clear
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)

        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        Task { await model.read(items) }
    }

    private func add(_ title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let last = WidgetTasks.load().all.last?.sortKey ?? -1
        let task = TaskItem(title: title, createdAt: Date(), sortKey: last + 1)
        SharedTasks.save(SharedTask(task: task))
        model.isSending = true
        // The sheet closes once iCloud has it, or after a few seconds; if it didn't get through,
        // the app sends it when it next runs.
        Task {
            if await Self.send(task) { SharedTasks.markSent(task.id) }
            WidgetTicks.announce()
            extensionContext?.completeRequest(returningItems: nil)
        }
    }

    private static func send(_ task: TaskItem) async -> Bool {
        let record = CKRecord(recordType: TaskItem.recordType, recordID: RecordMapper.recordID(task.id))
        task.fill(record)
        let config = CKOperation.Configuration()
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 6
        let database = CKContainer(identifier: SharedContainer.cloudContainerID).privateCloudDatabase
        do {
            let (saves, _) = try await database.configuredWith(configuration: config) { db in
                try await db.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys, atomically: false)
            }
            return (try? saves[record.recordID]?.get()) != nil
        } catch {
            return false
        }
    }
}

@MainActor
@Observable
final class ShareModel {
    var title = ""
    /// The user has typed in the field: a page title arriving late doesn't overwrite them.
    var edited = false
    var isSending = false
    var add: (String) -> Void = { _ in }
    var cancel: () -> Void = {}

    func read(_ items: [NSExtensionItem]) async {
        var text = items.compactMap { $0.attributedContentText?.string }.first { !$0.isEmpty }
        var url: URL?
        for provider in items.flatMap({ $0.attachments ?? [] }) {
            if url == nil, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                url = await Self.load(URL.self, from: provider)
            } else if text == nil, provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                text = await Self.load(String.self, from: provider)
            }
        }
        // Shared text that is itself a link counts as the link.
        if url == nil, let text, let link = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
           link.scheme?.hasPrefix("http") == true {
            url = link
        }
        if !edited { title = SharedTasks.title(text: text, url: url) }
        // A bare link: look up the page's title to name the task by.
        if let url, url.scheme?.hasPrefix("http") == true, title == url.absoluteString,
           let pageTitle = await Self.pageTitle(of: url), !edited {
            title = SharedTasks.title(text: pageTitle, url: url)
        }
    }

    private static func load(_ type: URL.Type, from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { value, _ in continuation.resume(returning: value) }
        }
    }

    private static func load(_ type: String.Type, from provider: NSItemProvider) async -> String? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: String.self) { value, _ in continuation.resume(returning: value) }
        }
    }

    private static func pageTitle(of url: URL) async -> String? {
        let provider = LPMetadataProvider()
        provider.timeout = 3
        return try? await provider.startFetchingMetadata(for: url).title
    }
}

/// A slip of Finito's paper over the app you shared from.
struct ShareCard: View {
    @Environment(ShareModel.self) private var model
    @FocusState private var focused: Bool

    private var canAdd: Bool { !model.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !model.isSending }

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            HStack {
                Button("Cancel", action: model.cancel)
                    .font(Theme.text(16, .medium))
                    .foregroundStyle(Theme.faded)
                Spacer()
                Text("Add to Finito")
                    .font(Theme.text(17, .semibold))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Add") { model.add(model.title) }
                    .font(Theme.text(16, .semibold))
                    .foregroundStyle(canAdd ? Theme.accent : Theme.faded.opacity(0.5))
                    .disabled(!canAdd)
                    .accessibilityIdentifier("shareAddButton")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            SketchRule(opacity: 0.75)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                SketchCheck(size: 22)
                    .opacity(0.4)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
                    .accessibilityHidden(true)
                TextField("New task", text: $model.title, axis: .vertical)
                    .font(Theme.text(18, .medium))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1...5)
                    .focused($focused)
                    .submitLabel(.done)
                    .onChange(of: model.title) { _, _ in if focused { model.edited = true } }
                    .onSubmit { if canAdd { model.add(model.title) } }
                    .accessibilityIdentifier("shareTitleField")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
            Text("It goes at the end of today’s list.")
                .font(Theme.text(13))
                .italic()
                .foregroundStyle(Theme.faded)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
        }
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            if model.isSending { ProgressView().tint(Theme.accent) }
        }
        .frame(maxWidth: 520)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, 80)
        .background(Color.black.opacity(0.25).ignoresSafeArea().onTapGesture(perform: model.cancel))
        .onAppear { focused = true }
    }
}
