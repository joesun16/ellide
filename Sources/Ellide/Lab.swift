#if DEBUG
import AppKit
import EllideCore
import SwiftUI

/// 只存在于调试构建：界面演示和真机测量。正式版里没有这些入口。
@MainActor enum Lab {
    /// --demo <目录>：用内存里的假数据看界面，不碰系统设置。
    static func demoDelegate(_ a: [String]) -> AppDelegate? {
        guard let i = a.firstIndex(of: "--demo"), i + 1 < a.count else { return nil }
        Paths.support = URL(fileURLWithPath: a[i + 1])
        Model.samples = ["cloud": ({ L("云盘") }, "cloud.fill"), "music": ({ L("音乐") }, "music.note"), "download": ({ L("下载") }, "arrow.down.circle"), "bell": ({ L("提醒") }, "bell.fill"),
                         "calendar": ({ L("日历") }, "calendar"), "key": ({ L("密码") }, "key.fill"), "shot": ({ L("截图") }, "camera.viewfinder"), "weather": ({ L("天气") }, "sun.max.fill")]
        return AppDelegate(model: Model(store: { MemoryListStore(apps: Model.samples.keys.sorted().map { ($0, true) }) }), demo: true)
    }

    /// --lab <输出目录> intro <zh-Hans|en> <每秒帧数>：把使用介绍逐帧存成 PNG，由 scripts/make-intro.sh 合成动图。
    private static func film(_ dir: String, _ lang: String, _ fps: Double) {
        Language.use(lang); var n = 0
        for step in IntroStep.allCases {
            for f in 0..<Int(step.duration * fps) { autoreleasepool {
                let r = ImageRenderer(content: VStack(spacing: 0) { IntroStage(step: step, t: Double(f) / fps); IntroCaption(step: step) }.background(.white).environment(\.colorScheme, .light))
                r.scale = 2
                if let i = r.cgImage { try? NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dir).appendingPathComponent(String(format: "%05d.png", n))) }
                n += 1
            } }
        }
    }

    /// --lab <输出文件> list：列出系统登记的条目和开关状态。
    static func runIfAsked(_ a: [String]) {
        guard let i = a.firstIndex(of: "--lab"), i + 2 < a.count else { return }
        if a[i + 2] == "intro", i + 4 < a.count { film(a[i + 1], a[i + 3], Double(a[i + 4]) ?? 20); exit(0) }
        var out = ""
        func say(_ s: String) { out += s + "\n" }
        switch a[i + 2] {
        case "list":
            do { for x in try MenuBarList(data: SystemListStore().read()).apps { say("\(x.allowed ? "on" : "off") \(x.id) \(x.helpers)") } } catch { say("\(error)") }
        case "raw":
            do { say(String(describing: try PropertyListSerialization.propertyList(from: SystemListStore().read(), format: nil))) } catch { say("\(error)") }
        default: say("unknown command")
        }
        try? out.write(toFile: a[i + 1], atomically: true, encoding: .utf8); exit(0)
    }
}
#endif
