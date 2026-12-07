#if DIRECT_DISTRIBUTION
import AppKit
import Security
import SwiftUI

/// Self-updater for the Mac build published on GitHub (the App Store build updates through
/// the App Store and doesn't include this).
///
/// Checks the latest release of the repository once a day, and if it's newer, offers to
/// install it. The downloaded app is only installed if it is signed with Finito's Developer ID
/// and notarized by Apple.
@MainActor
final class Updater {
    static let shared = Updater()

    private static let repository = "jannikf/finito"
    nonisolated private static let teamID = "37GC6X887W"
    private static let checkInterval: TimeInterval = 24 * 60 * 60

    /// Only a Developer ID build of Finito from our team, notarized by Apple, is accepted.
    nonisolated private static let requirement = """
        anchor apple generic and identifier "app.finito.Finito.mac" \
        and certificate leaf[subject.OU] = "\(teamID)" \
        and certificate 1[field.1.2.840.113635.100.6.2.6] exists \
        and certificate leaf[field.1.2.840.113635.100.6.1.13] exists \
        and notarized
        """

    struct Release {
        let version: String
        let notes: String
        let page: URL
        let zip: URL
    }

    enum UpdateError: LocalizedError {
        case message(String)
        var errorDescription: String? { if case .message(let m) = self { return m }; return nil }
    }

    private(set) var isBusy = false
    private var timer: Timer?
    /// The check or install under way, so the progress window's Cancel can stop it.
    private var work: Task<Void, Never>?

    var currentVersion: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0" }

    // MARK: Scheduling

    func start() {
        greetIfJustUpdated()
        timer = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { _ in
            MainActor.assumeIsolated { Updater.shared.checkIfDue() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { self.checkIfDue() }
    }

    private func checkIfDue() {
        guard UserDefaults.standard.bool(forKey: SettingsKey.autoUpdate) else { return }
        let last = UserDefaults.standard.object(forKey: SettingsKey.lastUpdateCheck) as? Date ?? .distantPast
        guard Date().timeIntervalSince(last) >= Self.checkInterval else { return }
        check(userInitiated: false)
    }

    // MARK: Check

    func check(userInitiated: Bool) {
        guard !isBusy else { return }
        isBusy = true
        work = Task {
            defer { isBusy = false; work = nil }
            do {
                let release = try await fetchLatestRelease()
                UserDefaults.standard.set(Date(), forKey: SettingsKey.lastUpdateCheck)
                guard Self.isVersion(release.version, newerThan: currentVersion) else {
                    if userInitiated {
                        await showAlert(title: String(localized: "Finito is up to date"),
                                        text: String(localized: "You have the latest version, \(currentVersion)."))
                    }
                    return
                }
                if !userInitiated,
                   UserDefaults.standard.string(forKey: SettingsKey.skippedUpdateVersion) == release.version { return }

                switch await askToInstall(release, allowSkip: !userInitiated) {
                case .alertFirstButtonReturn: break
                case .alertThirdButtonReturn:
                    UserDefaults.standard.set(release.version, forKey: SettingsKey.skippedUpdateVersion)
                    return
                default: return
                }
                try await install(release)
            } catch {
                if Task.isCancelled || (error as? URLError)?.code == .cancelled { return }
                if userInitiated {
                    await showAlert(title: String(localized: "Couldn’t update Finito"), text: error.localizedDescription)
                }
            }
        }
    }

    private func fetchLatestRelease() async throws -> Release {
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        struct Response: Decodable { let tag_name: String; let body: String?; let html_url: URL; let assets: [Asset] }

        // A hidden setting points the updater at a test feed. Whatever it serves still has
        // to pass the signature check before it's installed.
        let feed = UserDefaults.standard.string(forKey: "updateFeedURL").flatMap(URL.init(string:))
            ?? URL(string: "https://api.github.com/repos/\(Self.repository)/releases/latest")!
        var request = URLRequest(url: feed)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Finito/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw UpdateError.message(String(localized: "No response from GitHub.")) }
        if http.statusCode == 404 { throw UpdateError.message(String(localized: "No releases have been published yet.")) }
        guard http.statusCode == 200 else { throw UpdateError.message(String(localized: "GitHub answered with status \(http.statusCode).")) }

        let r = try JSONDecoder().decode(Response.self, from: data)
        let version = r.tag_name.hasPrefix("v") ? String(r.tag_name.dropFirst()) : r.tag_name
        guard let zip = r.assets.first(where: { $0.name.hasSuffix(".zip") })?.browser_download_url else {
            throw UpdateError.message(String(localized: "Release \(version) has no app download."))
        }
        return Release(version: version, notes: r.body ?? "", page: r.html_url, zip: zip)
    }

    nonisolated static func isVersion(_ a: String, newerThan b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0, y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    // MARK: Install

    private func install(_ release: Release) async throws {
        let target = Bundle.main.bundleURL
        if target.path.contains("/AppTranslocation/") {
            throw UpdateError.message(String(localized: "Move Finito to your Applications folder first, then open it from there."))
        }
        let parent = target.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parent.path) else {
            NSWorkspace.shared.open(release.page)
            throw UpdateError.message(String(localized: "Finito can’t write to \(parent.path). Download version \(release.version) from the page that just opened."))
        }

        // A staging folder on the same volume as the app, so the final swap is a rename.
        let staging = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                  appropriateFor: target, create: true)
        defer { try? FileManager.default.removeItem(at: staging) }

        // The download's progress, then the checks and the swap, in a window that stays up
        // until Finito quits to restart.
        let progress = UpdateProgress(version: release.version)
        let window = UpdateDialogWindow.show(progress.dialog { [weak self] in self?.work?.cancel() })
        defer { window.close() }

        let watcher = DownloadWatcher { received, total in
            Task { @MainActor in progress.received(received, of: total) }
        }
        let (downloaded, response) = try await URLSession.shared.download(from: release.zip, delegate: watcher)
        try Task.checkCancellation()
        progress.phase = .installing
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw UpdateError.message(String(localized: "The download failed."))
        }
        let zip = staging.appendingPathComponent("Finito.zip")
        try FileManager.default.moveItem(at: downloaded, to: zip)

        let newApp = try await Task.detached(priority: .userInitiated) { () throws -> URL in
            try Self.run("/usr/bin/ditto", ["-x", "-k", zip.path, staging.path])
            let app = staging.appendingPathComponent("Finito.app")
            try Self.verify(app)
            return app
        }.value

        let newVersion = Bundle(url: newApp)?.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        guard Self.isVersion(newVersion, newerThan: currentVersion) else {
            throw UpdateError.message(String(localized: "The download is version \(newVersion), not newer than \(currentVersion)."))
        }

        _ = try FileManager.default.replaceItemAt(target, withItemAt: newApp)
        progress.phase = .restarting
        UserDefaults.standard.set(currentVersion, forKey: SettingsKey.updatedFrom)
        relaunch(target)
        // Keep the window up while Finito quits.
        try? await Task.sleep(for: .seconds(5))
    }

    // MARK: After the restart

    /// The first launch after an update says so, in Gazza's words.
    private func greetIfJustUpdated() {
        guard let from = UserDefaults.standard.string(forKey: SettingsKey.updatedFrom) else { return }
        UserDefaults.standard.removeObject(forKey: SettingsKey.updatedFrom)
        guard Self.isVersion(currentVersion, newerThan: from) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { Task { await self.celebrate() } }
    }

    private func celebrate() async {
        await runModal(UpdateDialog(
            title: String(localized: "Bravissimo!"),
            text: String(localized: "You’ve updated Finito to version \(currentVersion).\nA flawless performance."),
            notes: nil,
            choices: [.init(title: String(localized: "Grazie!"), response: .alertFirstButtonReturn, primary: true)],
            art: "GazzaRevealEncore"))
    }

    /// For screenshots and checks: `-FinitoUpdated` greets as after an update, and
    /// `-FinitoUpdateProgress` plays the progress window with a pretend download.
    func previewIfAsked() {
        if Launch.has(.updated) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { Task { await self.celebrate() } }
        }
        guard Launch.has(.updateProgress) else { return }
        let progress = UpdateProgress(version: "9.9.9")
        var window: NSPanel?
        let pretend = Task {
            let total: Int64 = 9_800_000
            for step in 0...40 {
                progress.received(total * Int64(step) / 40, of: total)
                try? await Task.sleep(for: .milliseconds(100))
            }
            progress.phase = .installing
            try? await Task.sleep(for: .seconds(1.5))
            progress.phase = .restarting
            try? await Task.sleep(for: .seconds(2))
            window?.close()
        }
        window = UpdateDialogWindow.show(progress.dialog { pretend.cancel(); window?.close() })
    }

    /// Checks the code signature against `requirement`. Throws with the reason if it fails.
    nonisolated private static func verify(_ app: URL) throws {
        var code: SecStaticCode?
        var req: SecRequirement?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else {
            throw UpdateError.message(String(localized: "The downloaded app is damaged."))
        }
        guard SecRequirementCreateWithString(requirement as CFString, [], &req) == errSecSuccess, let req else {
            throw UpdateError.message(String(localized: "Internal error: invalid signature requirement."))
        }
        var cfError: Unmanaged<CFError>?
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        let status = SecStaticCodeCheckValidityWithErrors(code, flags, req, &cfError)
        guard status == errSecSuccess else {
            let reason = (cfError?.takeRetainedValue()).map { CFErrorCopyDescription($0) as String } ?? "error \(status)"
            throw UpdateError.message(String(localized: "The download isn't signed and notarized by Finito’s developer, so it wasn't installed (\(reason))."))
        }
    }

    nonisolated private static func run(_ tool: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw UpdateError.message(String(localized: "Couldn't unpack the download.")) }
    }

    /// Waits for this process to exit, then opens the new app.
    private func relaunch(_ app: URL) {
        let script = "while /bin/kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do /bin/sleep 0.2; done; /usr/bin/open \"$0\""
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", script, app.path]
        try? p.run()
        // Quit from a run-loop timer, not a main-queue block: the app's quit handler waits on
        // work that runs on the main queue, which can't run while a block of it is executing.
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { _ in
            MainActor.assumeIsolated { NSApp.terminate(nil) }
        }
    }

    // MARK: Dialogs

    private func askToInstall(_ release: Release, allowSkip: Bool) async -> NSApplication.ModalResponse {
        let notes = release.notes
            .replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // The returned codes are those an NSAlert would give: install, later, skip.
        var buttons = [UpdateDialog.Choice(title: String(localized: "Install and Restart"), response: .alertFirstButtonReturn, primary: true),
                       UpdateDialog.Choice(title: String(localized: "Later"), response: .alertSecondButtonReturn, isCancel: true)]
        if allowSkip { buttons.append(.init(title: String(localized: "Skip This Version"), response: .alertThirdButtonReturn)) }
        return await runModal(UpdateDialog(
            title: String(localized: "Finito \(release.version) is available"),
            text: String(localized: "You have version \(currentVersion). Finito will restart to finish the update."),
            notes: notes.isEmpty ? nil : notes,
            choices: buttons.reversed()))
    }

    @discardableResult
    private func showAlert(title: String, text: String) async -> NSApplication.ModalResponse {
        await runModal(UpdateDialog(title: title, text: text, notes: nil,
                                    choices: [.init(title: String(localized: "OK"), response: .alertFirstButtonReturn, primary: true)]))
    }

    /// Runs a dialog from the run loop rather than inside a Task, so the main queue keeps
    /// draining while it's open.
    private func runModal(_ dialog: UpdateDialog) async -> NSApplication.ModalResponse {
        await withCheckedContinuation { continuation in
            RunLoop.main.perform(inModes: [.default]) {
                MainActor.assumeIsolated {
                    continuation.resume(returning: UpdateDialogWindow.run(dialog))
                }
            }
        }
    }
}

// MARK: - Sketch dialog

/// The update dialogs of the sketches: a paper card with Gazza, a heavy title, faded
/// text, the release notes in a ruled box, and pencil buttons with the main one in red.
struct UpdateDialog: View {
    struct Choice: Identifiable {
        let title: String
        let response: NSApplication.ModalResponse
        var primary = false
        var isCancel = false
        var id: String { title }
    }

    let title: String
    let text: String
    let notes: String?
    /// Left to right, as shown.
    let choices: [Choice]
    /// Gazza at his laptop, or in another pose where the moment calls for one.
    var art = "GazzaUpdate"
    /// A download under way: its bar and status in place of the text.
    var progress: UpdateProgress? = nil
    var choose: (NSApplication.ModalResponse) -> Void = { _ in }

    static let width: CGFloat = 496
    static let shadow = CGSize(width: 5, height: 7)

    var body: some View {
        VStack(spacing: 0) {
            // The icon image carries the standard transparent margin around the artwork; this
            // size puts the visible artwork at the sketch's 68 pt.
            ReferenceGazza(asset: art)
                .frame(height: 160)
                .padding(.top, 26)
                .padding(.bottom, -2)
            Text(title)
                .font(Theme.text(29, .heavy))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 25)
                .padding(.top, 13)
            if let progress {
                UpdateProgressView(progress: progress)
                    .padding(.horizontal, 31)
                    .padding(.top, 14)
            } else {
                text16
            }
            if let notes {
                VStack(alignment: .leading, spacing: 12) {
                    Text(String(localized: "What’s new"))
                        .font(Theme.text(15, .semibold))
                        .foregroundStyle(Theme.ink)
                    ScrollView {
                        Text(notes)
                            .font(Theme.text(15))
                            .foregroundStyle(Theme.faded)
                            .lineSpacing(3)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollIndicators(.automatic)
                    .frame(maxHeight: 160)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 18)
                .frame(maxWidth: .infinity, minHeight: 103, alignment: .topLeading)
                .sketchCard(radius: 11, fill: Theme.paper)
                .padding(.horizontal, 26)
                .padding(.top, 38)
            }
            HStack(spacing: 10) {
                ForEach(choices) { choice in
                    let button = Button { choose(choice.response) } label: {
                        Text(choice.title).minimumScaleFactor(0.85)
                    }
                        .buttonStyle(SketchButtonStyle(primary: choice.primary, height: notes == nil ? 47 : 44))
                        .frame(width: buttonWidth(choice))
                        // Past the download, there's nothing left to cancel.
                        .disabled(cancelDone)
                        .opacity(cancelDone ? 0.4 : 1)
                    if choice.primary {
                        button.keyboardShortcut(.defaultAction)
                    } else if choice.isCancel {
                        button.keyboardShortcut(.cancelAction)
                    } else {
                        button
                    }
                }
            }
            .padding(.top, progress != nil ? 30 : notes == nil ? 46 : 26)
            .padding(.bottom, notes == nil ? 30 : 23)
        }
        .frame(width: Self.width)
        .background {
            ZStack {
                SketchShape(radius: 18).fill(shadowColor)
                    .offset(Self.shadow)
                SketchShape(radius: 18).fill(Theme.slip)
                PencilStroke(shape: SketchShape(radius: 18))
            }
        }
        .padding(.trailing, Self.shadow.width)
        .padding(.bottom, Self.shadow.height)
        .padding(8)
    }

    @Environment(\.colorScheme) private var colorScheme

    private var cancelDone: Bool { progress.map { $0.phase != .downloading } ?? false }

    private var text16: some View {
        Text(text)
            .font(Theme.text(16.5))
            .foregroundStyle(Theme.faded)
            .multilineTextAlignment(.center)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .padding(.horizontal, 31)
            .padding(.top, 11)
    }

    private var shadowColor: Color {
        colorScheme == .dark ? .black.opacity(0.4) : Color(red: 0.286, green: 0.176, blue: 0.129).opacity(0.18)
    }

    /// Widths from the sketch: a lone OK is 184 wide; three buttons fill the card.
    private func buttonWidth(_ choice: Choice) -> CGFloat {
        if choices.count == 1 { return 184 }
        switch choice.response {
        case .alertFirstButtonReturn: return 172
        case .alertSecondButtonReturn: return choices.count == 2 ? 172 : 104
        default: return 155
        }
    }
}

/// Hosts an `UpdateDialog` in a borderless panel and runs it modally.
@MainActor
enum UpdateDialogWindow {
    private final class Panel: NSPanel {
        var cancelResponse: NSApplication.ModalResponse = .cancel
        /// Set for a window shown without a modal session.
        var onCancel: (() -> Void)?
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { true }
        override func cancelOperation(_ sender: Any?) {
            if let onCancel { onCancel() } else { NSApp.stopModal(withCode: cancelResponse) }
        }
    }

    static func run(_ dialog: UpdateDialog) -> NSApplication.ModalResponse {
        var dialog = dialog
        dialog.choose = { response in NSApp.stopModal(withCode: response) }
        let panel = makePanel(dialog)
        panel.cancelResponse = (dialog.choices.first(where: \.isCancel) ?? dialog.choices.last)?.response ?? .cancel
        let response = NSApp.runModal(for: panel)
        panel.orderOut(nil)
        return response
    }

    /// Shows the dialog without waiting for it, as the progress of an update is shown. Its
    /// buttons and Escape call `choose`, and the caller closes it.
    static func show(_ dialog: UpdateDialog) -> NSPanel {
        let panel = makePanel(dialog)
        panel.onCancel = { dialog.choose(.cancel) }
        return panel
    }

    private static func makePanel(_ dialog: UpdateDialog) -> Panel {
        let panel = Panel(contentRect: .zero, styleMask: [.borderless, .fullSizeContentView],
                          backing: .buffered, defer: false)
        let controller = NSHostingController(rootView: dialog)
        controller.sizingOptions = [.preferredContentSize]
        panel.contentViewController = controller
        panel.setContentSize(controller.sizeThatFits(in: NSSize(width: 1000, height: 2000)))
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovableByWindowBackground = true
        panel.level = .modalPanel
        panel.isReleasedWhenClosed = false
        panel.title = dialog.title
        panel.center()
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        return panel
    }
}

// MARK: - Progress

/// How far an update has got, for its progress window.
@MainActor @Observable
final class UpdateProgress {
    enum Phase { case downloading, installing, restarting }

    let version: String
    var phase = Phase.downloading
    private(set) var receivedBytes: Int64 = 0
    private(set) var totalBytes: Int64 = 0

    init(version: String) { self.version = version }

    var fraction: Double {
        switch phase {
        case .downloading: totalBytes > 0 ? min(1, Double(receivedBytes) / Double(totalBytes)) : 0
        case .installing, .restarting: 1
        }
    }

    func received(_ bytes: Int64, of total: Int64) {
        guard phase == .downloading else { return }
        receivedBytes = bytes
        totalBytes = total
    }

    /// The progress window: a Cancel that works until the download is in.
    func dialog(cancel: @escaping () -> Void) -> UpdateDialog {
        UpdateDialog(title: String(localized: "Updating Finito"), text: "", notes: nil,
                     choices: [.init(title: String(localized: "Cancel"), response: .cancel, isCancel: true)],
                     progress: self, choose: { _ in cancel() })
    }
}

/// The status line over a pigment bar in a pencil-drawn track.
struct UpdateProgressView: View {
    let progress: UpdateProgress

    var body: some View {
        VStack(spacing: 12) {
            Text(status)
                .font(Theme.text(16.5))
                .foregroundStyle(Theme.faded)
                .multilineTextAlignment(.center)
                .contentTransition(.opacity)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    SketchShape(radius: 7).fill(Theme.paper)
                    Pigment(shape: SketchShape(radius: 7))
                        .frame(width: max(16, g.size.width * progress.fraction))
                        .opacity(progress.fraction > 0 ? 1 : 0)
                    PencilStroke(shape: SketchShape(radius: 7))
                }
            }
            .frame(height: 16)
            .animation(.easeOut(duration: 0.2), value: progress.fraction)
            Text(detail)
                .font(Theme.text(13.5))
                .foregroundStyle(Theme.faded)
                .monospacedDigit()
        }
        .animation(.easeInOut(duration: 0.2), value: progress.phase)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status)
        .accessibilityValue(Text(progress.fraction, format: .percent.precision(.fractionLength(0))))
    }

    private var status: String {
        switch progress.phase {
        case .downloading: String(localized: "Downloading Finito \(progress.version)…")
        case .installing: String(localized: "Checking and installing…")
        case .restarting: String(localized: "Installed. Restarting Finito…")
        }
    }

    private var detail: String {
        guard progress.phase == .downloading else { return progress.phase == .restarting ? String(localized: "See you in a moment.") : " " }
        guard progress.totalBytes > 0 else { return " " }
        let style = ByteCountFormatStyle(style: .file)
        return String(localized: "\(progress.receivedBytes.formatted(style)) of \(progress.totalBytes.formatted(style))")
    }
}

/// Passes on a download's bytes as they arrive.
private final class DownloadWatcher: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let report: @Sendable (Int64, Int64) -> Void
    private var observation: NSKeyValueObservation?

    init(_ report: @escaping @Sendable (Int64, Int64) -> Void) { self.report = report }

    func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
        let report = report
        // The task's progress counts in hundredths; its byte counts are the real sizes.
        observation = task.progress.observe(\.fractionCompleted) { [weak task] _, _ in
            guard let task else { return }
            report(task.countOfBytesReceived, task.countOfBytesExpectedToReceive)
        }
    }
}
#endif
