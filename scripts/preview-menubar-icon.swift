import AppKit

// Deliberately drawn on an 18-point grid. Detail is limited to one crest and eye.
func gazzaHead(in c: CGContext, colour: CGColor, cutout: CGColor? = nil) {
    c.setFillColor(colour)
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 0.8, y: 6.2))
    p.addLine(to: CGPoint(x: 6.1, y: 5.3))
    p.addCurve(to: CGPoint(x: 12.6, y: 2.8), control1: CGPoint(x: 7.6, y: 2.3), control2: CGPoint(x: 10.1, y: 1.8))
    p.addCurve(to: CGPoint(x: 17.1, y: 5.0), control1: CGPoint(x: 14.0, y: 3.9), control2: CGPoint(x: 15.1, y: 5.1))
    p.addCurve(to: CGPoint(x: 14.5, y: 6.8), control1: CGPoint(x: 16.3, y: 6.3), control2: CGPoint(x: 15.3, y: 6.7))
    p.addLine(to: CGPoint(x: 16.9, y: 7.8))
    p.addCurve(to: CGPoint(x: 14.1, y: 9.2), control1: CGPoint(x: 16.2, y: 9.0), control2: CGPoint(x: 15.2, y: 9.3))
    p.addCurve(to: CGPoint(x: 13.9, y: 15.8), control1: CGPoint(x: 12.6, y: 11.1), control2: CGPoint(x: 13.1, y: 13.7))
    p.addLine(to: CGPoint(x: 6.8, y: 15.8))
    p.addCurve(to: CGPoint(x: 6.4, y: 9.1), control1: CGPoint(x: 7.5, y: 12.8), control2: CGPoint(x: 6.4, y: 10.8))
    p.addLine(to: CGPoint(x: 0.8, y: 6.2))
    p.closeSubpath()
    c.addPath(p); c.fillPath()
    // The slanted eye is a real alpha cutout, so the template works on any menu bar.
    c.saveGState()
    if let cutout { c.setFillColor(cutout) } else { c.setBlendMode(.clear) }
    let eye = CGMutablePath()
    eye.move(to: CGPoint(x: 6.5, y: 6.0))
    eye.addLine(to: CGPoint(x: 11.7, y: 6.8))
    eye.addCurve(to: CGPoint(x: 6.5, y: 6.0), control1: CGPoint(x: 10.2, y: 10.1), control2: CGPoint(x: 7.0, y: 9.3))
    eye.closeSubpath(); c.addPath(eye); c.fillPath(); c.restoreGState()
    c.setFillColor(colour)
    c.fillEllipse(in: CGRect(x: 7.1, y: 6.5, width: 1.5, height: 1.7))
}

func context(width: Int, height: Int) -> CGContext {
    CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}
func write(_ c: CGContext, _ path: String) throws {
    let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}
let output = CommandLine.arguments[1]
try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
for scale in [1,2] {
    let c = context(width: 18 * scale, height: 18 * scale)
    c.translateBy(x: 0, y: CGFloat(18 * scale)); c.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    gazzaHead(in: c, colour: NSColor.black.cgColor)
    try write(c, "\(output)/gazza-head\(scale == 2 ? "@2x" : "").png")
}
// Review board: actual 18pt and enlarged, on light and dark menu bars.
let c = context(width: 960, height: 360)
c.translateBy(x: 0, y: 360); c.scaleBy(x: 1, y: -1)
for (i, dark) in [false,true].enumerated() {
    let x = CGFloat(i * 480)
    c.setFillColor((dark ? NSColor(calibratedWhite: 0.12, alpha: 1) : NSColor(calibratedWhite: 0.96, alpha: 1)).cgColor)
    c.fill(CGRect(x: x, y: 0, width: 480, height: 360))
    c.saveGState(); c.translateBy(x: x + 70, y: 60); c.scaleBy(x: 10, y: 10)
    gazzaHead(in: c, colour: (dark ? NSColor.white : NSColor.black).cgColor, cutout: (dark ? NSColor(calibratedWhite: 0.12, alpha: 1) : NSColor(calibratedWhite: 0.96, alpha: 1)).cgColor); c.restoreGState()
    c.saveGState(); c.translateBy(x: x + 320, y: 150); c.scaleBy(x: 2, y: 2)
    gazzaHead(in: c, colour: (dark ? NSColor.white : NSColor.black).cgColor, cutout: (dark ? NSColor(calibratedWhite: 0.12, alpha: 1) : NSColor(calibratedWhite: 0.96, alpha: 1)).cgColor); c.restoreGState()
}
try write(c, "\(output)/menu-bar-proposal.png")
