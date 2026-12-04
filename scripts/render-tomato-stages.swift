import AppKit
import SwiftUI

/// Exports the actual uniform-scale / crossfade treatment as aligned, transparent frames.
/// Run: swift scripts/render-tomato-stages.swift <repository-root> <output-directory>
@MainActor
struct TomatoStage: View {
    let whole: NSImage
    let mush: NSImage
    let growth: CGFloat
    let mix: CGFloat

    var body: some View {
        ZStack {
            Image(nsImage: whole).resizable().scaledToFit().opacity(1 - mix)
            Image(nsImage: mush).resizable().scaledToFit().opacity(mix)
        }
        .scaleEffect(growth)
    }
}

@MainActor
func export<V: View>(_ view: V, size: CGSize, to url: URL) throws {
    let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
    renderer.proposedSize = ProposedViewSize(size)
    renderer.scale = 2
    renderer.isOpaque = false
    guard let cgImage = renderer.cgImage,
          let data = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else {
        throw NSError(domain: "TomatoStages", code: 1)
    }
    try data.write(to: url)
}

@MainActor
func run() throws {
    let args = CommandLine.arguments
    guard args.count == 3 else {
        fatalError("Usage: swift render-tomato-stages.swift <repository-root> <output-directory>")
    }
    let root = URL(fileURLWithPath: args[1]), output = URL(fileURLWithPath: args[2])
    let assets = root.appendingPathComponent("Shared/Resources/Assets.xcassets")
    guard let whole = NSImage(contentsOf: assets.appendingPathComponent("TomatoWhole.imageset/TomatoWhole.png")),
          let mush = NSImage(contentsOf: assets.appendingPathComponent("TomatoMush.imageset/TomatoMush.png")) else {
        fatalError("Tomato source artwork is missing")
    }
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    let stages: [(CGFloat, CGFloat)] = [
        (0.50, 0), (0.60, 0), (0.70, 0), (0.80, 0), (0.90, 0), (1.00, 0),
        (1.00, 0.25), (1.00, 0.50), (1.00, 0.75), (1.00, 1.00)
    ]
    let labels = ["Fresh", "Growing", "Growing", "Growing", "Growing", "Full size",
                  "25% mush", "50% mush", "75% mush", "Tomato mush"]
    var manifest: [[String: Any]] = []
    for (index, stage) in stages.enumerated() {
        let filename = String(format: "tomato-%02d.png", index + 1)
        try export(TomatoStage(whole: whole, mush: mush, growth: stage.0, mix: stage.1),
                   size: CGSize(width: 256, height: 256), to: output.appendingPathComponent(filename))
        manifest.append(["file": filename, "stage": index + 1, "scale": stage.0,
                         "mushFraction": stage.1, "phase": index < 6 ? "swipe" : "committed-delete"])
    }
    let grid = VStack(spacing: 20) {
        ForEach(0..<2) { row in
            HStack(spacing: 12) {
                ForEach(0..<5) { column in
                    let index = row * 5 + column
                    VStack(spacing: 6) {
                        TomatoStage(whole: whole, mush: mush, growth: stages[index].0, mix: stages[index].1)
                            .frame(width: 180, height: 180)
                        Text(String(format: "%02d", index + 1)).font(.system(size: 16, weight: .semibold))
                        Text(labels[index]).font(.system(size: 13))
                    }
                    .frame(width: 180)
                }
            }
        }
    }
    .padding(24)
    .foregroundStyle(Color(red: 0.17, green: 0.11, blue: 0.09))
    .background(Color(red: 1, green: 0.97, blue: 0.92))
    try export(grid, size: CGSize(width: 996, height: 540), to: output.appendingPathComponent("tomato-stages.png"))
    let data = try JSONSerialization.data(withJSONObject: ["width": 512, "height": 512,
                                                          "transparent": true, "frames": manifest], options: [.prettyPrinted, .sortedKeys])
    try data.write(to: output.appendingPathComponent("manifest.json"))
    print("Exported 10 aligned frames and the overview to \(output.path)")
}

try MainActor.assumeIsolated { try run() }
