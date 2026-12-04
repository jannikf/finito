import AppKit
import SwiftUI

/// Assembles a labeled overview of the ten generated drawings without altering the frames.
@MainActor
func run() throws {
    guard CommandLine.arguments.count == 2 else { fatalError("Pass the decay-stages directory") }
    let folder = URL(fileURLWithPath: CommandLine.arguments[1])
    let labels = ["Fresh", "Softening", "Bruised", "Buckling", "Splitting", "Burst open",
                  "Collapsing", "Pulp heap", "Breaking down", "Mush"]
    let images = try (1...10).map { index in
        let file = folder.appendingPathComponent(String(format: "tomato-%02d.png", index))
        guard let image = NSImage(contentsOf: file) else { throw NSError(domain: "MissingFrame", code: index) }
        return image
    }
    let overview = VStack(spacing: 20) {
        ForEach(0..<2) { row in
            HStack(spacing: 12) {
                ForEach(0..<5) { column in
                    let index = row * 5 + column
                    VStack(spacing: 6) {
                        Image(nsImage: images[index]).resizable().scaledToFit()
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
    .frame(width: 996, height: 540)
    let renderer = ImageRenderer(content: overview)
    renderer.proposedSize = ProposedViewSize(width: 996, height: 540)
    renderer.scale = 2
    guard let cg = renderer.cgImage,
          let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
        fatalError("Unable to render overview")
    }
    try data.write(to: folder.appendingPathComponent("tomato-decay-overview.png"))
    print("Overview saved")
}

try MainActor.assumeIsolated { try run() }
