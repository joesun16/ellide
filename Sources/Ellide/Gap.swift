import AppKit

/// macOS 15 没有逐个应用的开关，改用位置：收起时，在三个点左边放一个很宽的空白项，把再往左的图标推出屏幕；展开时把它拿掉。
/// 空白项属于自己的进程，留白退出或崩溃时系统会立刻收走，图标随之回来，所以不需要恢复记录。
@MainActor final class Gap {
    static let dotsName = "ellide"
    private static let name = "ellide-gap"
    private var item: NSStatusItem?
    var isOn: Bool { item != nil }

    /// 系统按保存的位置值排列图标：值越大越靠左，没有值的排在最左边。创建图标之前写好才有效。
    static func key(_ n: String) -> String { "NSStatusItem Preferred Position \(n)" }
    /// 在创建三个点之前调用。第一次使用时让它排在其他应用图标的右边，重新开机后顺序也不变。
    static func anchorDots() { if UserDefaults.standard.object(forKey: key(dotsName)) == nil { UserDefaults.standard.set(0.0, forKey: key(dotsName)) } }

    /// 返回 false 表示没能放到紧挨三个点的左边；这时已经拿掉，图标都还在。
    func show(leftOf dots: NSStatusItem) async -> Bool {
        guard item == nil else { return true }
        UserDefaults.standard.set(UserDefaults.standard.double(forKey: Self.key(Self.dotsName)) + 0.01, forKey: Self.key(Self.name))
        let i = NSStatusBar.system.statusItem(withLength: 1); i.autosaveName = Self.name; i.button?.isEnabled = false; item = i
        // 先放一个最窄的，确认位置正确再撑开，三个点就不会被推走。
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(25))
            guard item === i else { return true }  // 等待时又点了一次，已经展开
            if let s = i.button?.window?.frame, let d = dots.button?.window?.frame, s.width > 1, abs(s.maxX - d.minX) < 2 { resize(); return true }
        }
        hide(); return false
    }
    func hide() { if let i = item { item = nil; NSStatusBar.system.removeStatusItem(i) } }
    /// 比最宽的屏幕还宽就够了；系统最多给 5000 左右。
    func resize() { item?.length = min(5000, (NSScreen.screens.map(\.frame.width).max() ?? 2000) + 200) }
}
