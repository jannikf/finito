import AppKit
import SwiftUI

/// Assembles the manifest's drawings without altering the frames.
@MainActor
func run() throws {
    guard (2...3).contains(CommandLine.arguments.count) else { fatalError("Pass the decay-stages directory and optionally --transition") }
    let folder = URL(fileURLWithPath: CommandLine.arguments[1])
    let transition = CommandLine.arguments.last == "--transition"
    let corrections = CommandLine.arguments.last == "--corrections"
    struct Manifest: Decodable { let frames: [Frame] }
    struct Frame: Decodable { let file: String; let label: String; let stage: Int; let reviewLabel: String? }
    let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: folder.appendingPathComponent("manifest.json")))
    let frames = corrections ? Array(manifest.frames[1...6]) : (transition ? Array(manifest.frames[2...5]) : manifest.frames)
    let labels = frames.map(\.label)
    let columns = corrections ? 3 : (transition || frames.count == 16 ? 4 : 5)
    let rows = (labels.count + columns - 1) / columns
    let height = CGFloat(rows * 246 + 48)
    let width = CGFloat(columns * 180 + (columns - 1) * 12 + 48)
    let images = try frames.enumerated().map { index, frame in
        let file = folder.appendingPathComponent(frame.file)
        guard let image = NSImage(contentsOf: file) else { throw NSError(domain: "MissingFrame", code: index) }
        return image
    }
    let overview = VStack(spacing: 20) {
        ForEach(0..<rows, id: \.self) { row in
            HStack(spacing: 12) {
                ForEach(0..<columns, id: \.self) { column in
                    let index = row * columns + column
                    if index < images.count {
                    VStack(spacing: 6) {
                        Image(nsImage: images[index]).resizable().scaledToFit()
                            .frame(width: 180, height: 180)
                        Text(frames[index].reviewLabel ?? String(format: "%02d", frames[index].stage)).font(.system(size: 16, weight: .semibold))
                        Text(labels[index]).font(.system(size: 13))
                    }
                    .frame(width: 180)
                    }
                }
            }
        }
    }
    .padding(24)
    .foregroundStyle(Color(red: 0.17, green: 0.11, blue: 0.09))
    .background(Color(red: 1, green: 0.97, blue: 0.92))
    .frame(width: width, height: height)
    let renderer = ImageRenderer(content: overview)
    renderer.proposedSize = ProposedViewSize(width: width, height: height)
    renderer.scale = 2
    guard let cg = renderer.cgImage,
          let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
        fatalError("Unable to render overview")
    }
    try data.write(to: folder.appendingPathComponent(corrections ? "tomato-corrections.png" : (transition ? "tomato-transition-03-06.png" : "tomato-decay-overview.png")))
    print("Overview saved")
}

try MainActor.assumeIsolated { try run() }
