import SwiftUI
import XCTest
@testable import Finito

/// Every line Gazza can say has to fit the stage above him: two lines at most, at both the
/// regular and the compact size. A third line would run into what's below.
@MainActor
final class GazzaSpeechFitTests: XCTestCase {
    private var everyLine: Set<String> {
        var lines = Set(GazzaDirector.Event.allCases.flatMap(\.lines))
        let hours: [GazzaReaction.Hour] = [.morning, .afternoon, .evening, .lateNight]
        for open in [0, 1, 3, 7, 12] {
            for completed in [0, 2] {
                for curtain in [false, true] {
                    for drafting in [false, true] {
                        for hour in hours {
                            lines.formUnion(GazzaReaction.repertoire(open: open, completed: completed,
                                                                     afterCurtain: curtain, drafting: drafting,
                                                                     hour: hour).lines)
                        }
                    }
                }
            }
        }
        return lines
    }

    private func height(of line: String, size: CGFloat, width: CGFloat) -> CGFloat {
        let speech = GazzaSpeech(text: line, size: size)
            .frame(width: width)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.dynamicTypeSize, .large)
        let renderer = ImageRenderer(content: speech)
        renderer.scale = 1
        return renderer.cgImage.map { CGFloat($0.height) } ?? .infinity
    }

    func testEveryLineFitsInTwoLines() {
        assertFitInTwoLines(everyLine.sorted())
    }

    /// The Danish and Italian lines too: a translation mustn't push the bubble to a third line.
    func testEveryTranslatedLineFitsInTwoLines() throws {
        for language in ["da", "it"] {
            let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"), "No \(language) strings")
            let bundle = try XCTUnwrap(Bundle(path: path))
            let lines = everyLine.sorted().map { bundle.localizedString(forKey: $0, value: nil, table: nil) }
            XCTAssertNotEqual(lines, everyLine.sorted(), "\(language): Gazza's lines aren't translated")
            assertFitInTwoLines(lines, language: language)
        }
    }

    private func assertFitInTwoLines(_ lines: [String], language: String = "en") {
        // The Today stage at its two sizes, and the empty workbench.
        for (size, width) in [(CGFloat(26), CGFloat(160)), (22, 136), (22, 140)] {
            let pointer = SpeechPointer()
            let twoLines = 2 * size * 28 / 26 + size * 6 / 26 + pointer.to.height
            for line in lines {
                XCTAssertLessThanOrEqual(height(of: line, size: size, width: width), twoLines + 2,
                                         "\(language): \"\(line)\" needs more than two lines at \(Int(size)) pt in \(Int(width)) pt")
            }
        }
    }

    func testBreaksNeverMakeMoreThanTwoLines() {
        for line in everyLine {
            for phrasing in GazzaSpeech.phrasings(of: line) {
                XCTAssertLessThanOrEqual(phrasing.split(separator: "\n").count, 2, phrasing)
            }
        }
        XCTAssertTrue(GazzaSpeech.phrasings(of: "Fetch my fainting couch.").contains("Fetch my\nfainting couch."))
    }
}
