import AppKit
import EllideCore

/// 自动收起。只在图标展开、而且用户选了时间的时候工作；只看鼠标位置和窗口的层级、位置，不读内容，不需要权限。
@MainActor final class AutoHide {
    private var timer: Timer?, idle: IdleTimer?
    private let hide: () -> Void
    init(hide: @escaping () -> Void) { self.hide = hide }

    /// seconds 为 0 时停下。已经在按同样的时间计时就不打断。
    func run(_ seconds: Int) {
        guard seconds > 0 else { timer?.invalidate(); timer = nil; idle = nil; return }
        guard timer == nil || idle?.delay != TimeInterval(seconds) else { return }
        timer?.invalidate(); idle = IdleTimer(delay: seconds, now: Self.now)
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        t.tolerance = 0.2; RunLoop.main.add(t, forMode: .common); timer = t
    }
    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    private func tick() {
        if idle?.tick(now: Self.now, touched: Self.pointerInMenuBar || NSApp.isActive, open: { Self.somethingOpen }) == true { run(0); hide() }
    }

    private static func barHeight(_ s: NSScreen) -> CGFloat { max(24, s.frame.maxY - s.visibleFrame.maxY) }
    static var pointerInMenuBar: Bool {
        let p = NSEvent.mouseLocation
        return NSScreen.screens.contains { $0.frame.insetBy(dx: -1, dy: -1).contains(p) && p.y >= $0.frame.maxY - barHeight($0) }
    }
    /// 有打开的菜单，或者有面板挂在菜单栏下面。
    static var somethingOpen: Bool {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let screens = NSScreen.screens, top = screens.first?.frame.maxY ?? 0
        return list.contains { w in
            guard let layer = w[kCGWindowLayer as String] as? Int, let b = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b), (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.05 else { return false }
            if layer == Int(CGWindowLevelForKey(.popUpMenuWindow)) { return r.height > 40 }
            guard layer > 0, layer < Int(CGWindowLevelForKey(.screenSaverWindow)), r.height > 60 else { return false }
            return screens.contains { s in
                let y = top - s.frame.maxY  // 这块屏幕顶边在窗口坐标里的位置；面板的箭头会伸进菜单栏几个点
                return r.width < s.frame.width * 0.8 && r.midX > s.frame.minX && r.midX < s.frame.maxX && r.minY >= y + barHeight(s) - 14 && r.minY <= y + barHeight(s) + 24
            }
        }
    }
}
