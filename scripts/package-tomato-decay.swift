import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Packages the approved drawings at more than 3x their largest in-app display size.
/// The full-resolution masters stay in Brand; padding and proportions are preserved.
let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath)
let source = root.appendingPathComponent("Brand/Finito/delete-tomato/decay-stages-15")
let catalog = root.appendingPathComponent("Finito/Resources/TomatoDecay.xcassets")
struct Manifest: Decodable { let frames: [Frame] }
struct Frame: Decodable { let file: String; let stage: Int }
let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: source.appendingPathComponent("manifest.json")))
func json(_ object: Any, to url: URL) throws {
    try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]).write(to: url)
}
try FileManager.default.createDirectory(at: catalog, withIntermediateDirectories: true)
try json(["info": ["author": "xcode", "version": 1]], to: catalog.appendingPathComponent("Contents.json"))
for frame in manifest.frames {
    let name = String(format: "TomatoDecay%02d", frame.stage)
    let folder = catalog.appendingPathComponent(name + ".imageset")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    guard let input = CGImageSourceCreateWithURL(source.appendingPathComponent(frame.file) as CFURL, nil),
          let image = CGImageSourceCreateThumbnailAtIndex(input, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 384,
            kCGImageSourceCreateThumbnailWithTransform: true
          ] as CFDictionary),
          let destination = CGImageDestinationCreateWithURL(folder.appendingPathComponent(name + ".png") as CFURL,
                                                            UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Cannot package \(frame.file)")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fatalError("Cannot save \(name)") }
    try json(["images": [["filename": name + ".png", "idiom": "universal"]],
              "info": ["author": "xcode", "version": 1]], to: folder.appendingPathComponent("Contents.json"))
}
print("Packaged \(manifest.frames.count) tomato frames")
