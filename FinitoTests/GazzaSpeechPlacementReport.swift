import SwiftUI
import XCTest
@testable import Finito

/// A review of every line Gazza says, drawn where it's said: on Today over his pose, or on the
/// empty and "All done!" screens. For each it measures whether the words run into Gazza (or
/// the title), whether the pencil line touches him, and how far the line starts from the
/// words. It writes a table and a picture of each to `FINITO_SPEECH_REPORT`, and runs only
/// when that is set:
///
///     TEST_RUNNER_FINITO_SPEECH_REPORT=/tmp/speech xcodebuild test … \
///         -only-testing:FinitoTests/GazzaSpeechPlacementReport
@MainActor
final class GazzaSpeechPlacementReport: XCTestCase {
    private struct Case {
        let place: String
        let scene: String
        let pose: GazzaPose?
        let cleared: Bool
        let line: String
    }

    private struct Bitmap {
        let width: Int, height: Int
        var pixels: [UInt8]

        init?(_ image: CGImage?) {
            guard let image else { return nil }
            width = image.width; height = image.height
            pixels = [UInt8](repeating: 0, count: width * height * 4)
            let drawn: Bool = pixels.withUnsafeMutableBytes { raw in
                guard let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                              bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
                return true
            }
            if !drawn { return nil }
        }

        func alpha(_ x: Int, _ y: Int) -> Int { Int(pixels[(y * width + x) * 4 + 3]) }

        func differs(from other: Bitmap, _ x: Int, _ y: Int) -> Bool {
            let i = (y * width + x) * 4
            var sum = 0
            for c in 0..<4 { sum += abs(Int(pixels[i + c]) - Int(other.pixels[i + c])) }
            return sum > 60
        }
    }

    private static let scale: CGFloat = 2

    private func render(_ view: some View) -> (CGImage?, Bitmap?) {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .light)
            .environment(\.dynamicTypeSize, .large))
        renderer.scale = Self.scale
        let image = renderer.cgImage
        return (image, Bitmap(image))
    }

    private func view(_ c: Case, line: String, compact: Bool) -> AnyView {
        if let pose = c.pose {
            return AnyView(TodayOverture(reaction: GazzaReaction(line: line, pose: pose), openCount: 3, compact: compact)
                .frame(width: compact ? 362 : 356))
        }
        return AnyView(WorkbenchState(cleared: c.cleared, completedCount: c.cleared ? 4 : 0,
                                      reaction: GazzaReaction(line: line, pose: .satisfied), compact: compact,
                                      openCompleted: {})
            .page
            .frame(width: compact ? 420 : 402)
            .fixedSize(horizontal: false, vertical: true))
    }

    private var cases: [Case] {
        var out: [Case] = []
        func add(_ place: String, _ scene: String, _ pose: GazzaPose?, cleared: Bool = false, _ lines: [String]) {
            for line in Set(lines).sorted() { out.append(Case(place: place, scene: scene, pose: pose, cleared: cleared, line: line)) }
        }
        let hours: [GazzaReaction.Hour] = [.morning, .afternoon, .evening, .lateNight]
        for hour in hours {
            let r = GazzaReaction.repertoire(open: 0, completed: 0, afterCurtain: false, drafting: false, hour: hour)
            add("Empty Today", r.scene, nil, r.lines)
        }
        let allDone = GazzaReaction.repertoire(open: 0, completed: 2, afterCurtain: false, drafting: false, hour: .morning)
        add("All done", allDone.scene, nil, cleared: true, allDone.lines)
        for (open, completed, curtain) in [(1, 0, false), (1, 2, true), (1, 2, false), (3, 2, true), (3, 0, false), (7, 0, false), (12, 0, false)] {
            let r = GazzaReaction.repertoire(open: open, completed: completed, afterCurtain: curtain, drafting: false, hour: .morning)
            add("Today", r.scene, r.pose, r.lines)
        }
        let more = GazzaReaction.repertoire(open: 0, completed: 2, afterCurtain: false, drafting: true, hour: .morning)
        add("Today", more.scene, more.pose, more.lines)
        for event in GazzaDirector.Event.allCases {
            switch event {
            case .cleared, .grandFinale, .cutToCurtain: add("All done", "\(event)", nil, cleared: true, event.lines)
            case .cancelledShow: add("Empty Today", "\(event)", nil, event.lines)
            default: add("Today", "\(event)", event.pose, event.lines)
            }
        }
        return out
    }

    func testReportWhereGazzasWordsMeetHim() throws {
        let directory = ProcessInfo.processInfo.environment["FINITO_SPEECH_REPORT"] ?? ""
        try XCTSkipIf(directory.isEmpty, "Set FINITO_SPEECH_REPORT to write the report")
        let folder = URL(fileURLWithPath: directory)
        try FileManager.default.createDirectory(at: folder.appending(path: "images"), withIntermediateDirectories: true)
        GazzaSpeech.still = true
        defer { GazzaSpeech.still = false; GazzaSpeech.hidesPointer = false; GazzaSpeech.hidesWords = false }
        let defaults = UserDefaults.standard
        let costumeBefore = defaults.object(forKey: GazzaWardrobe.overrideKey)
        defer { defaults.set(costumeBefore, forKey: GazzaWardrobe.overrideKey) }

        var rows = ["device\tcostume\tplace\tscene\tpose\tline\twordsOnArt_pt2\tpointerOnArt_pt2\tpointerGap_pt\timage"]
        var done = Set<String>()
        for costume in ["none", "christmas"] {
            defaults.set(costume, forKey: GazzaWardrobe.overrideKey)
            for compact in [false, true] {
                let device = compact ? "Mac" : "iPhone"
                let only = ProcessInfo.processInfo.environment["FINITO_SPEECH_POSE"]
                for c in cases where only == nil || c.pose?.rawValue == only {
                    let key = "\(device)|\(costume)|\(c.place)|\(c.pose?.rawValue ?? "")|\(c.line)"
                    if !done.insert(key).inserted { continue }
                    // The same layout three times: no words or line, the words alone, and both.
                    GazzaSpeech.hidesWords = true; GazzaSpeech.hidesPointer = true
                    let (_, bare) = render(view(c, line: c.line, compact: compact))
                    GazzaSpeech.hidesWords = false
                    let (_, words) = render(view(c, line: c.line, compact: compact))
                    GazzaSpeech.hidesPointer = false
                    let (image, full) = render(view(c, line: c.line, compact: compact))
                    guard let bare, let full, let words,
                          bare.width == full.width, bare.height == full.height,
                          words.width == full.width, words.height == full.height else {
                        rows.append("\(device)\t\(costume)\t\(c.place)\t\(c.scene)\t\(c.pose?.rawValue ?? "-")\t\(c.line)\t?\t?\t?\t")
                        continue
                    }
                    let m = measure(bare: bare, full: full, words: words)
                    let name = String(format: "%05d.png", rows.count)
                    if let image { try write(image, to: folder.appending(path: "images/\(name)")) }
                    let area = Double(Self.scale * Self.scale)
                    rows.append([device, costume, c.place, c.scene, c.pose?.rawValue ?? "-", c.line,
                                 String(format: "%.0f", Double(m.wordsOnArt) / area),
                                 String(format: "%.0f", Double(m.pointerOnArt) / area),
                                 String(format: "%.1f", m.pointerGap / Self.scale), name].joined(separator: "\t"))
                }
            }
        }
        try rows.joined(separator: "\n").write(to: folder.appending(path: "report.tsv"), atomically: true, encoding: .utf8)
    }

    /// Pixels of the words over the art (anything drawn without the words: Gazza, the title),
    /// pixels of the pencil line over it, and how far the line's start is from the words.
    private func measure(bare: Bitmap, full: Bitmap, words: Bitmap) -> (wordsOnArt: Int, pointerOnArt: Int, pointerGap: CGFloat) {
        var wordsOnArt = 0, pointerOnArt = 0
        var minX = Int.max, maxX = Int.min, maxY = Int.min
        var start: (x: Int, y: Int)? = nil
        for y in 0..<full.height {
            for x in 0..<full.width {
                let art = bare.alpha(x, y) > 90
                let isWords = words.differs(from: bare, x, y)
                let isPointer = !isWords && full.differs(from: words, x, y)
                if isWords {
                    minX = min(minX, x); maxX = max(maxX, x); maxY = max(maxY, y)
                    if art { wordsOnArt += 1 }
                }
                if isPointer {
                    if art { pointerOnArt += 1 }
                    if start == nil { start = (x, y) }
                }
            }
        }
        var gap: CGFloat = 0
        if let start, minX <= maxX {
            let dx = start.x < minX ? minX - start.x : (start.x > maxX ? start.x - maxX : 0)
            let dy = max(0, start.y - maxY)
            gap = CGFloat((dx * dx + dy * dy)).squareRoot()
        }
        return (wordsOnArt, pointerOnArt, gap)
    }

    private func write(_ image: CGImage, to url: URL) throws {
        #if canImport(UIKit)
        try XCTUnwrap(UIImage(cgImage: image).pngData()).write(to: url)
        #endif
    }
}
