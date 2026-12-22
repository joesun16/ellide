// Draws the app icon and writes Resources/AppIcon.icns.  Usage: swift scripts/make-icon.swift
// 留白：一张纸，两点墨，一枚朱印。
import AppKit

let space = CGColorSpace(name: CGColorSpace.displayP3)!
func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(colorSpace: space, components: [r, g, b, a])! }
func gradient(_ a: CGColor, _ b: CGColor) -> CGGradient { CGGradient(colorsSpace: space, colors: [a, b] as CFArray, locations: [0, 1])! }
/// 连续曲率圆角（超椭圆），和系统图标的外形一致。
func squircle(_ r: CGRect, _ n: CGFloat = 5) -> CGPath {
    let p = CGMutablePath(), a = r.width / 2, b = r.height / 2
    for i in 0...720 {
        let t = CGFloat(i) / 720 * 2 * .pi, c = cos(t), s = sin(t)
        let q = CGPoint(x: r.midX + a * (c < 0 ? -1 : 1) * pow(abs(c), 2 / n), y: r.midY + b * (s < 0 ? -1 : 1) * pow(abs(s), 2 / n))
        i == 0 ? p.move(to: q) : p.addLine(to: q)
    }
    p.closeSubpath(); return p
}
func draw(_ size: Int) -> CGImage {
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    let body = CGRect(x: 100, y: 100, width: 824, height: 824), paper = squircle(body)
    c.saveGState(); let k = CGFloat(size) / 1024; c.setShadow(offset: CGSize(width: 0, height: -10 * k), blur: 22 * k,  /* 阴影不随坐标缩放 */ color: color(0, 0, 0, 0.28)); c.addPath(paper); c.setFillColor(color(0.97, 0.96, 0.93)); c.fillPath(); c.restoreGState()
    c.saveGState(); c.addPath(paper); c.clip()
    c.drawLinearGradient(gradient(color(0.995, 0.99, 0.975), color(0.925, 0.91, 0.875)), start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    c.addPath(squircle(body.insetBy(dx: 2, dy: 2))); c.setStrokeColor(color(1, 1, 1, 0.75)); c.setLineWidth(4); c.strokePath(); c.restoreGState()
    // 小尺寸时点画大一些，16 像素下仍然分得清。
    let small = size <= 32, d: CGFloat = small ? 158 : 132, gap: CGFloat = small ? 222 : 212
    for x in [512 - gap, 512] {
        let r = CGRect(x: x - d / 2, y: 512 - d / 2, width: d, height: d)
        c.saveGState(); c.addEllipse(in: r); c.clip()
        c.drawLinearGradient(gradient(color(0.24, 0.25, 0.29), color(0.09, 0.095, 0.12)), start: CGPoint(x: x, y: r.maxY), end: CGPoint(x: x, y: r.minY), options: []); c.restoreGState()
    }
    let e = d * 1.06, seal = CGRect(x: 512 + gap - e / 2, y: 512 - e / 2, width: e, height: e)
    c.saveGState(); c.addPath(CGPath(roundedRect: seal, cornerWidth: e * 0.24, cornerHeight: e * 0.24, transform: nil)); c.clip()
    c.drawLinearGradient(gradient(color(0.9, 0.27, 0.2), color(0.74, 0.14, 0.11)), start: CGPoint(x: 0, y: seal.maxY), end: CGPoint(x: 0, y: seal.minY), options: []); c.restoreGState()
    return c.makeImage()!
}
func png(_ i: CGImage, _ u: URL) { try! NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: u) }

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let set = FileManager.default.temporaryDirectory.appendingPathComponent("ellide-\(getpid()).iconset")
try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] { png(draw(s), set.appendingPathComponent("icon_\(s)x\(s).png")); png(draw(s * 2), set.appendingPathComponent("icon_\(s)x\(s)@2x.png")) }
let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil"); p.arguments = ["-c", "icns", set.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try! p.run(); p.waitUntilExit()
try! FileManager.default.createDirectory(at: root.appendingPathComponent("docs"), withIntermediateDirectories: true)
png(draw(256), root.appendingPathComponent("docs/icon.png")); try? FileManager.default.removeItem(at: set)
exit(p.terminationStatus)
