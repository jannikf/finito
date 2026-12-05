import SwiftUI

/// The left page of the Duo opened up: what's done today, across the fold from what's still
/// to do. A tick on the right lands here; a tap on a finished check sends it back. Gazza
/// stands at the foot of the page, the same Gazza who otherwise perches on Up Next, so he
/// moves here rather than appearing twice.
struct GazzaPage: View {
    enum Scene { case tasks, empty, cleared }

    let reaction: GazzaReaction
    let scene: Scene
    /// The page's side margin, as the list's on the right page.
    let inset: CGFloat
    @Environment(FinitoStore.self) private var store

    private var asset: String {
        switch scene {
        case .tasks: GazzaTaskArtwork(pose: reaction.pose).rawValue
        case .empty: "GazzaEmptyTrousers"
        case .cleared: "GazzaCleared"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Where "Today" sits on the right page, so the two titles face each other.
                    NotebookTitle(title: store.filedToday.isEmpty ? "Done today"
                                  : String(localized: "Done today · \(store.filedToday.count)"), size: SketchNavHeader.titleSize)
                        .padding(.top, 16 + SketchNavHeader.titleDrop)
                        .padding(.bottom, 14)
                    DoneTodayList()
                }
                .padding(.horizontal, inset)
                .padding(.bottom, 20)
                .animation(.snappy(duration: 0.3), value: store.filedToday.map(\.id))
            }
            .scrollIndicators(.hidden)
            gazza
        }
    }

    /// Gazza at the foot of the page with his line beside him.
    private var gazza: some View {
        HStack(alignment: .bottom, spacing: 0) {
            GazzaSpeech(text: reaction.line, size: 26,
                        pointer: SpeechPointer(at: 0.75, to: CGSize(width: 22, height: 26), bow: 7))
                .frame(width: 170)
                .padding(.bottom, 92)
                .swapVeiled()
            ReferenceGazza(asset: asset)
                .frame(height: 170)
                .swapVeiled()
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 10)
        .animation(.easeInOut(duration: 0.3), value: asset)
    }
}
