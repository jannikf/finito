import SwiftUI

/// What a picked file holds, before any of it is added (Settings → Import tasks): how many
/// tasks, a few of their titles, and where the ones without a day go.
struct ImportReview: View {
    let result: TaskImport.Result
    let cancel: () -> Void
    let add: (FinitoStore.ImportUndated) -> Void
    @AppStorage(Feature.someday.key) private var somedayOn = false
    @State private var toSomeday = false

    private var count: Int { result.items.count }
    private var hasUndated: Bool { result.items.contains { $0.plan == nil && $0.rule == nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(count == 0 ? String(localized: "Nothing to import") : String(localized: "Import \(count) tasks?"))
                .font(Theme.text(23, .heavy))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(Theme.text(15))
                .foregroundStyle(Theme.faded)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 7)
            if count > 0, somedayOn, hasUndated {
                Toggle(isOn: $toSomeday) {
                    Text("Put the ones without a day on Someday")
                        .font(Theme.text(15.5, .medium))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .toggleStyle(SketchToggleStyle())
                .padding(.top, 16)
                .accessibilityIdentifier("importToSomeday")
            }
            HStack(spacing: 10) {
                if count > 0 {
                    Button("Cancel", action: cancel)
                        .buttonStyle(SketchButtonStyle(primary: false, height: 40))
                        .accessibilityIdentifier("importCancel")
                    Button("Import") { add(toSomeday && somedayOn ? .someday : .today) }
                        .buttonStyle(SketchButtonStyle(primary: true, height: 40))
                        .accessibilityIdentifier("importConfirm")
                } else {
                    Button("OK", action: cancel)
                        .buttonStyle(SketchButtonStyle(primary: true, height: 40))
                        .accessibilityIdentifier("importCancel")
                }
            }
            .padding(.top, 24)
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .sketchCard(radius: 18)
        .background {
            SketchShape(radius: 18).fill(Color(red: 0.165, green: 0.114, blue: 0.09).opacity(0.18))
                .offset(x: 3, y: 6)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { cancel() }
        .accessibilityIdentifier("importReview")
    }

    private var message: String {
        guard count > 0 else {
            return String(localized: "Finito reads a Todoist backup, a spreadsheet saved as CSV with a column of titles, or a list with a task on each line, such as to-dos copied from Things.")
        }
        let titles = result.items.prefix(3).map { "“\($0.title)”" }
        let names = count > 3
            ? String(localized: "\(titles.joined(separator: ", ")) and \(count - 3) more")
            : ListFormatter.localizedString(byJoining: titles)
        return String(localized: "From \(result.source.name): \(names). They go at the end of Today, or on the day the file gives them.")
    }
}
