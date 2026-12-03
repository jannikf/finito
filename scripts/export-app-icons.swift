import AppKit
import ImageIO

// Export the approved full-bleed masters for iOS, the picker, and the inset Mac icon.
func load(_ path: String) -> CGImage {
    let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(source, 0, nil)!
}
func render(_ image: CGImage, size: Int, mac: Bool = false) -> CGImage {
    let alpha = mac ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: alpha.rawValue)!
    c.interpolationQuality = .high
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    if mac {
        let inset = CGFloat(size) * 60 / 1024
        let bounds = rect.insetBy(dx: inset, dy: inset)
        let radius = bounds.width * 0.22
        c.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
        c.clip()
        c.draw(image, in: bounds)
    } else {
        c.draw(image, in: rect)
    }
    return c.makeImage()!
}
func write(_ image: CGImage, _ path: String) throws {
    let output = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(output, image, nil)
    guard CGImageDestinationFinalize(output) else { throw CocoaError(.fileWriteUnknown) }
}
let root = CommandLine.arguments[3]
let red = load(CommandLine.arguments[1]), cream = load(CommandLine.arguments[2])
try write(render(red, size: 1024), "\(root)/AppIcon.appiconset/AppIcon.png")
try write(render(cream, size: 1024), "\(root)/FinitoAlternate.appiconset/FinitoAlternate.png")
try write(render(red, size: 256), "\(root)/IconPreviewPomodoro.imageset/IconPreviewPomodoro.png")
try write(render(cream, size: 256), "\(root)/IconPreviewMozzarella.imageset/IconPreviewMozzarella.png")
let contents = try Data(contentsOf: URL(fileURLWithPath: "\(root)/MacAppIcon.appiconset/Contents.json"))
let entries = (try JSONSerialization.jsonObject(with: contents) as! [String: Any])["images"] as! [[String: String]]
for entry in entries {
    let points = Int(entry["size"]!.split(separator: "x")[0])!
    let scale = entry["scale"] == "2x" ? 2 : 1
    try write(render(red, size: points * scale, mac: true), "\(root)/MacAppIcon.appiconset/\(entry["filename"]!)")
}
print("Exported iPhone primary/alternate, picker previews, and all 10 Mac icon representations.")
