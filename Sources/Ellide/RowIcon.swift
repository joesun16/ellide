import AppKit
import SwiftUI

/// 设置清单里的应用图标。向系统要图标可能很慢，所以放到后台读、画好再显示；三个点和收起展开从不等它。
struct RowIcon: View {
    enum Source: Hashable { case file(String), symbol(String), none }
    let source: Source
    @State private var image: NSImage?
    var body: some View {
        Group {
            if case .symbol(let s) = source { Image(systemName: s).resizable().scaledToFit() }
            else if let image { Image(nsImage: image).resizable().scaledToFit() }
            else { RoundedRectangle(cornerRadius: 5).fill(.quaternary) }
        }.task(id: source) { if case .file(let p) = source { image = await Self.load(p) } }
    }

    @MainActor private static var cache: [String: NSImage] = [:]
    private static let queue = DispatchQueue(label: "ellide.icons", qos: .userInitiated)
    @MainActor private static func load(_ path: String) async -> NSImage? {
        if let i = cache[path] { return i }
        let drawn: CGImage? = await withCheckedContinuation { c in
            queue.async {
                var r = NSRect(x: 0, y: 0, width: 44, height: 44)  // 这里就画成位图，免得显示时又回头找系统要
                let icon = NSWorkspace.shared.icon(forFile: path), g = CGContext(data: nil, width: 44, height: 44, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                if let i = icon.cgImage(forProposedRect: &r, context: nil, hints: nil) { g?.interpolationQuality = .high; g?.draw(i, in: CGRect(x: 0, y: 0, width: 44, height: 44)) }
                c.resume(returning: g?.makeImage())
            }
        }
        guard let drawn else { return nil }
        let i = NSImage(cgImage: drawn, size: NSSize(width: 22, height: 22)); cache[path] = i; return i
    }
}
