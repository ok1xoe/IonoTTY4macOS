// Draws the application icon, the XY tuning scope (two crossed ellipses: mark lies flat, space stands).
// From the repository root: swift tools/make_icon.swift   writes apple/AppIcon.icns and screenshots/icon.png
import AppKit

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
let amber = rgb(1.0, 0.78, 0.20), green = rgb(0.30, 1.0, 0.50)
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

func render(_ size: Int) -> CGImage {
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                      space: srgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let k = CGFloat(size) / 1024
    c.scaleBy(x: k, y: k)
    // the macOS grid: an 824 pt plate in a 1024 pt canvas; shadows are given in pixels, hence k
    let plate = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10 * k), blur: 28 * k, color: rgb(0, 0, 0, 0.35))
    c.addPath(plate); c.setFillColor(rgb(0.04, 0.08, 0.07)); c.fillPath()
    c.restoreGState()
    c.addPath(plate); c.clip()
    let background = CGGradient(colorsSpace: srgb, colors: [rgb(0.06, 0.12, 0.10), rgb(0.01, 0.03, 0.03)] as CFArray, locations: nil)!
    c.drawLinearGradient(background, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

    c.setStrokeColor(rgb(0.3, 1.0, 0.5, 0.18)); c.setLineWidth(8)
    c.strokeEllipse(in: CGRect(x: 172, y: 172, width: 680, height: 680))
    c.move(to: CGPoint(x: 172, y: 512)); c.addLine(to: CGPoint(x: 852, y: 512))
    c.move(to: CGPoint(x: 512, y: 172)); c.addLine(to: CGPoint(x: 512, y: 852))
    c.strokePath()

    // thin lines would vanish in the smallest sizes
    let weight: CGFloat = size <= 32 ? 56 : size <= 64 ? 40 : 26
    for (w, h, color) in [(CGFloat(600), CGFloat(150), green), (150, 600, amber)] {
        for i in 0..<5 {
            let j = CGFloat(i - 2) * 9
            c.setStrokeColor(color.copy(alpha: 0.28)!); c.setLineWidth(9)
            c.strokeEllipse(in: CGRect(x: 512 - (w + j) / 2, y: 512 - (h - j) / 2, width: w + j, height: h - j))
        }
        c.saveGState()
        c.setShadow(offset: .zero, blur: 40 * k, color: color)
        c.setStrokeColor(color); c.setLineWidth(weight)
        c.strokeEllipse(in: CGRect(x: 512 - w / 2, y: 512 - h / 2, width: w, height: h))
        c.restoreGState()
    }
    return c.makeImage()!
}

func save(_ image: CGImage, _ url: URL) throws {
    try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: url)
}

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("IonoTTY-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    try save(render(points), iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    try save(render(points * 2), iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", "-o", "apple/AppIcon.icns", iconset.path]
try iconutil.run()
iconutil.waitUntilExit()
try FileManager.default.removeItem(at: iconset)
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
try save(render(256), URL(fileURLWithPath: "screenshots/icon.png"))
