import SwiftUI

struct DeletedTasksView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SketchPage(title: "Deleted tasks", back: { dismiss() }, backTitle: "Today",
                   headerID: "deletedTasksHeader", showsWordmark: false) {
            DeletedTasksContent()
        }
    }
}
