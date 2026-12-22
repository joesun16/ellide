#if DEBUG
import AppKit
import EllideCore

/// 只存在于调试构建：界面演示和真机测量。正式版里没有这些入口。
@MainActor enum Lab {
    /// --demo <目录>：用内存里的假数据看界面，不碰系统设置。
    static func demoDelegate(_ a: [String]) -> AppDelegate? {
        guard let i = a.firstIndex(of: "--demo"), i + 1 < a.count else { return nil }
        Paths.support = URL(fileURLWithPath: a[i + 1])
        return AppDelegate(model: Model(store: { MemoryListStore(apps: ["finder", "Safari", "Music", "Notes", "Photos", "mail", "reminders", "iCal", "weather", "Chess"].map { ("com.apple.\($0)", true) } + [("com.apple.Maps", false)]) }), demo: true)
    }

    /// --lab <输出文件> list：列出系统登记的条目和开关状态。
    static func runIfAsked(_ a: [String]) {
        guard let i = a.firstIndex(of: "--lab"), i + 2 < a.count else { return }
        var out = ""
        func say(_ s: String) { out += s + "\n" }
        switch a[i + 2] {
        case "list":
            do { for x in try MenuBarList(data: SystemListStore().read()).apps { say("\(x.allowed ? "on" : "off") \(x.id) \(x.helpers)") } } catch { say("\(error)") }
        default: say("unknown command")
        }
        try? out.write(toFile: a[i + 1], atomically: true, encoding: .utf8); exit(0)
    }
}
#endif
