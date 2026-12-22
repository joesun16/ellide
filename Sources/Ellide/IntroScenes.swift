import EllideCore
import SwiftUI

/// 首次使用介绍的动画。每一幕都只由时间 t 决定画面，应用内播放和导出动图用的是同一份代码。
enum IntroStep: Int, CaseIterable {
    case install, openAnyway  // 应用打开之前的步骤，只出现在说明文档的动图里
    case toggle, access, choose, arrange
    static func inApp(_ m: EllideCore.Method) -> [IntroStep] { m == .spacer ? [.toggle, .arrange] : [.toggle, .access, .choose, .arrange] }

    var duration: Double {
        switch self { case .install: 4.5; case .openAnyway: 7.5; case .toggle: 11; case .access: 6.5; case .choose: 7.5; case .arrange: 9.5 }
    }
    /// 开启「减弱动态效果」时停在这一刻。
    var still: Double {
        switch self { case .install: 2.2; case .openAnyway: 5.6; case .toggle: 8.4; case .access: 3.6; case .choose: 5.6; case .arrange: 4.6 }
    }
    var title: String {
        switch self {
        case .install: L("拖进 Applications")
        case .openAnyway: L("第一次打开，点「仍要打开」")
        case .toggle: L("点三个点收起，再点展开")
        case .access: L("授权一次")
        case .choose: L("勾选要收起的应用")
        case .arrange: L("排到三个点左边")
        }
    }
    var detail: String {
        switch self {
        case .install: L("打开安装包，把 Ellide 拖到旁边的 Applications 文件夹。")
        case .openAnyway: L("目前的版本没有经过苹果公证，会被拦下一次。\n到「系统设置 → 隐私与安全性」放行。")
        case .toggle: L("展开的是真正的图标，照常点击就好。再点一次收起，也可以在设置里选自动收起。")
        case .access: L("点「选择文件夹…」，再点「允许访问」。文件夹已经选好，不用改。")
        case .choose: L("勾上就收进三个点。以后右键点三个点，随时可以打开设置。")
        case .arrange: L("按住 ⌘ 可以拖动菜单栏图标。要收起的放在左边，切换时右边就完全不动。")
        }
    }
}

// MARK: 时间与颜色

/// t 从 a 到 b 时，从 0 平滑地走到 1。
private func ease(_ t: Double, _ a: Double, _ b: Double) -> Double { let x = min(max((t - a) / (b - a), 0), 1); return x * x * (3 - 2 * x) }
private func mix(_ a: CGFloat, _ b: CGFloat, _ p: Double) -> CGFloat { a + (b - a) * p }

private enum Ink {
    static let ink = Color(red: 0.13, green: 0.135, blue: 0.16), soft = Color(red: 0.42, green: 0.42, blue: 0.44), line = Color.black.opacity(0.1)
    static let paper = Color(red: 0.985, green: 0.98, blue: 0.965), seal = Color(red: 0.8, green: 0.2, blue: 0.15)
}

// MARK: 舞台

/// 560 × 300 的一角屏幕。始终用纸色，不随深色模式变化。
struct IntroStage: View {
    static let size = CGSize(width: 560, height: 300)
    let step: IntroStep, t: Double
    var body: some View {
        ZStack(alignment: .topLeading) {
            Wallpaper()
            Group {
                switch step {
                case .install: InstallScene(t: t)
                case .openAnyway: OpenAnywayScene(t: t)
                case .toggle: ToggleScene(t: t)
                case .access: AccessScene(t: t)
                case .choose: ChooseScene(t: t)
                case .arrange: ArrangeScene(t: t)
                }
            }.opacity(ease(t, 0, 0.3) * (1 - ease(t, step.duration - 0.3, step.duration)))
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading).clipped()
        .environment(\.colorScheme, .light).accessibilityHidden(true)
    }
}

private struct Wallpaper: View {
    var body: some View {
        Canvas { c, s in
            c.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(Gradient(colors: [Color(red: 0.955, green: 0.945, blue: 0.915), Color(red: 0.9, green: 0.895, blue: 0.875)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)))
            func hill(_ y: CGFloat, _ a: CGFloat, _ k: CGFloat, _ shift: CGFloat, _ o: Double) {
                var p = Path(); p.move(to: CGPoint(x: 0, y: s.height))
                for x in stride(from: CGFloat(0), through: s.width, by: 4) { p.addLine(to: CGPoint(x: x, y: y - a * (sin(x / k + shift) + 0.4 * sin(x / k * 2.3 + shift * 2)))) }
                p.addLine(to: CGPoint(x: s.width, y: s.height)); p.closeSubpath()
                c.fill(p, with: .linearGradient(Gradient(colors: [Ink.ink.opacity(o), Ink.ink.opacity(0)]), startPoint: CGPoint(x: 0, y: y - a), endPoint: CGPoint(x: 0, y: y + 90)))
            }
            hill(215, 20, 95, 0.6, 0.13); hill(258, 16, 70, 2.4, 0.17)
        }
    }
}

/// 菜单栏。items 从右往左排；v 是显示程度，0 为完全收起、不占位置。
private struct Bar: View {
    struct Item { var symbol: String, v = 1.0, x: CGFloat? = nil, lift = 0.0, lit = 0.0 }
    static let right: CGFloat = 476
    static let dots = "ellipsis"
    /// 主角是菜单栏的几幕用大尺寸，菜单栏只是配角时用小尺寸。
    var k: CGFloat = 1.4
    let items: [Item]
    static func slot(_ k: CGFloat = 1.4) -> CGFloat { 32 * k }
    static func height(_ k: CGFloat = 1.4) -> CGFloat { 34 * k }
    /// 每个图标的中心位置。
    static func centers(_ items: [Item], _ k: CGFloat = 1.4) -> [CGFloat] {
        let slot = slot(k)
        var x = right
        return items.map { i in x -= slot * i.v; return i.x ?? x + slot * i.v / 2 }
    }
    var body: some View {
        let xs = Self.centers(items, k), h = Self.height(k)
        ZStack(alignment: .topLeading) {
            Rectangle().fill(.white.opacity(0.72)).frame(width: IntroStage.size.width, height: h)
            Rectangle().fill(Ink.line).frame(width: IntroStage.size.width, height: 0.5).offset(y: h)
            HStack(spacing: 13 * k) { Text(L("访达")).fontWeight(.bold); Text(L("文件")); if k < 1.2 { Text(L("编辑")); Text(L("显示")) } }.font(.system(size: 13 * k)).foregroundStyle(Ink.ink).fixedSize().frame(height: h).offset(x: 18)
            Text(verbatim: "9:41").font(.system(size: 13 * k, weight: .medium)).monospacedDigit().foregroundStyle(Ink.ink).fixedSize().position(x: 516, y: h / 2)
            ForEach(items.indices, id: \.self) { n in
                let i = items[n]
                ZStack {
                    RoundedRectangle(cornerRadius: 6).fill(Ink.ink.opacity(0.12 * i.lit)).frame(width: 30, height: 24)
                    if i.lift > 0 { RoundedRectangle(cornerRadius: 7).fill(.white).shadow(color: .black.opacity(0.25), radius: 5, y: 3).frame(width: 30, height: 26).opacity(i.lift) }
                    if i.symbol == Self.dots { HStack(spacing: 3) { ForEach(0..<3, id: \.self) { d in Circle().fill(d == 2 ? Ink.seal : Ink.ink).frame(width: 4.6, height: 4.6) } } }
                    else { Image(systemName: i.symbol).font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.ink) }
                }
                .scaleEffect(k * (0.5 + 0.5 * i.v + 0.08 * i.lift)).opacity(i.v).position(x: xs[n], y: h / 2 + 3 * i.lift).zIndex(i.lift)
            }
        }
    }
}

/// 鼠标：依次经过各个位置，clicks 是按下的时刻。
private struct Cursor: View {
    let t: Double, path: [(Double, CGPoint)], clicks: [Double]
    private var at: CGPoint {
        var p = path[0].1
        for (a, b) in zip(path, path.dropFirst()) where t > a.0 { let k = ease(t, a.0, b.0); p = CGPoint(x: mix(a.1.x, b.1.x, k), y: mix(a.1.y, b.1.y, k)) }
        return p
    }
    var body: some View {
        let p = at, press = clicks.map { ease(t, $0 - 0.12, $0) * (1 - ease(t, $0, $0 + 0.18)) }.max() ?? 0
        ZStack(alignment: .topLeading) {
            ForEach(clicks, id: \.self) { c in
                let k = ease(t, c, c + 0.55)
                if t > c && k < 1 { Circle().stroke(Ink.seal.opacity(1 - k), lineWidth: 2).frame(width: 12 + 26 * k, height: 12 + 26 * k).position(p) }
            }
            Arrow().fill(.black).overlay(Arrow().stroke(.white, style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))).shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
                .frame(width: 13, height: 20).scaleEffect(1.15 - 0.15 * press, anchor: .topLeading).offset(x: p.x, y: p.y)
        }
    }
    private struct Arrow: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path(); p.addLines([(0, 0), (0, 16.5), (3.8, 13), (6.4, 19), (9, 17.9), (6.5, 12), (11.8, 12)].map { CGPoint(x: $0.0, y: $0.1) }); p.closeSubpath(); return p
        }
    }
}

// MARK: 小零件

private struct Panel<C: View>: View {
    let w: CGFloat, h: CGFloat; var r: CGFloat = 12; @ViewBuilder let content: C
    var body: some View {
        content.frame(width: w, height: h).background(Ink.paper, in: RoundedRectangle(cornerRadius: r)).overlay(RoundedRectangle(cornerRadius: r).strokeBorder(Ink.line)).compositingGroup().shadow(color: .black.opacity(0.2), radius: 14, y: 7)
    }
}
private struct Pill: View {
    let text: String, w: CGFloat; var main = false, press = 0.0
    var body: some View {
        Text(text).font(.system(size: 13, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 8).foregroundStyle(main ? .white : Ink.ink).frame(width: w, height: 28)
            .background(main ? Ink.seal : Color.black.opacity(0.07), in: Capsule()).overlay(Capsule().fill(.black.opacity(0.2 * press)))
    }
}
private func pressed(_ t: Double, _ at: Double) -> Double { ease(t, at - 0.1, at) * (1 - ease(t, at + 0.05, at + 0.25)) }
private struct AppIcon: View {
    let size: CGFloat
    var body: some View { Image(nsImage: NSApp.applicationIconImage).resizable().interpolation(.high).frame(width: size, height: size) }
}

// MARK: 每一幕

/// 收起 → 展开 → 点真正的图标，菜单照常弹出，图标不会收回。
private struct ToggleScene: View {
    let t: Double
    var body: some View {
        let hide = [1.9, 9.3], show = 4.0, open = 6.1, close = 7.9
        let v = t < show ? 1 - ease(t, hide[0], hide[0] + 0.45) : ease(t, show, show + 0.45) * (1 - ease(t, hide[1], hide[1] + 0.45))
        let menu = ease(t, open, open + 0.18) * (1 - ease(t, close, close + 0.18))
        let items = [Bar.Item(symbol: "battery.75percent"), .init(symbol: "wifi"), .init(symbol: Bar.dots), .init(symbol: "arrow.down.circle", v: v), .init(symbol: "music.note", v: v), .init(symbol: "cloud.fill", v: v, lit: menu), .init(symbol: "bell.fill", v: v)]
        let full = Bar.centers(items.map { var i = $0; i.v = 1; return i }), dots = CGPoint(x: full[2], y: 28), cloud = CGPoint(x: full[5], y: 28)
        ZStack(alignment: .topLeading) {
            Bar(items: items)
            Panel(w: 172, h: 98, r: 9) {
                VStack(alignment: .leading, spacing: 9) {
                    Label(L("已同步"), systemImage: "checkmark.circle.fill"); Divider(); Text(L("打开文件夹")); Text(L("暂停同步"))
                }.font(.system(size: 13)).foregroundStyle(Ink.ink).padding(.horizontal, 12).frame(maxWidth: .infinity, alignment: .leading)
            }.scaleEffect(0.96 + 0.04 * menu, anchor: .top).opacity(menu).offset(x: cloud.x - 24, y: Bar.height() + 5)
            note(L("已收起，左边空出来了"), ease(t, 2.4, 2.7) * (1 - ease(t, 3.8, 4.0)))
            note(L("照常使用，点了也不会收回"), ease(t, 6.5, 6.8) * (1 - ease(t, 9.0, 9.25)))
            Cursor(t: t, path: [(0.6, CGPoint(x: 330, y: 190)), (1.7, dots), (4.8, dots), (5.8, cloud), (6.7, cloud), (7.5, CGPoint(x: cloud.x + 40, y: 104)), (8.1, CGPoint(x: cloud.x + 40, y: 104)), (9.0, dots), (9.9, dots)], clicks: [hide[0], show, open, close, hide[1]])
        }
    }
    private func note(_ s: String, _ o: Double) -> some View {
        Text(s).font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.ink).fixedSize().padding(.horizontal, 14).padding(.vertical, 8).background(.white.opacity(0.75), in: Capsule()).opacity(o).position(x: 280, y: 225)
    }
}

/// 设置窗口 → 系统选择框 → 完成。
private struct AccessScene: View {
    let t: Double
    var body: some View {
        let ask = 1.7, allow = 4.1, panel = ease(t, ask + 0.1, ask + 0.45) * (1 - ease(t, allow + 0.1, allow + 0.4)), done = ease(t, allow + 0.4, allow + 0.8)
        ZStack(alignment: .topLeading) {
            Panel(w: 320, h: 190) {
                ZStack {
                    VStack(spacing: 14) {
                        Image(systemName: "folder.badge.gearshape").font(.system(size: 36)).foregroundStyle(Ink.soft)
                        Text(L("允许留白切换菜单栏开关")).font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.ink)
                        Pill(text: L("选择文件夹…"), w: 130, main: true, press: pressed(t, ask))
                    }.opacity(1 - done)
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 46)).foregroundStyle(Ink.seal).scaleEffect(0.6 + 0.4 * done)
                        Text(L("授权完成")).font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.ink)
                    }.opacity(done)
                }
            }.offset(x: 120, y: 55)
            Panel(w: 400, h: 226) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) { Image(systemName: "folder.fill").foregroundStyle(Ink.soft); Text(verbatim: "group.com.apple.controlcenter").fontWeight(.semibold).foregroundStyle(Ink.ink) }.font(.system(size: 13)).padding(14)
                    Divider()
                    VStack(alignment: .leading, spacing: 12) { ForEach([150, 110, 180], id: \.self) { w in HStack(spacing: 8) { RoundedRectangle(cornerRadius: 3).fill(Ink.ink.opacity(0.12)).frame(width: 14, height: 14); Capsule().fill(Ink.ink.opacity(0.1)).frame(width: CGFloat(w), height: 8) } } }.padding(16)
                    Spacer(minLength: 0); Divider()
                    HStack { Spacer(); Pill(text: L("取消"), w: 84); Pill(text: L("允许访问"), w: 116, main: true, press: pressed(t, allow)) }.padding(12)
                }
            }.scaleEffect(0.95 + 0.05 * panel).opacity(panel).offset(x: 80, y: 40)
            Cursor(t: t, path: [(0.5, CGPoint(x: 440, y: 270)), (1.5, CGPoint(x: 290, y: 208)), (2.6, CGPoint(x: 290, y: 208)), (3.8, CGPoint(x: 415, y: 243))], clicks: [ask, allow])
        }
    }
}

/// 每勾选一个，菜单栏里对应的图标就收走一个。
private struct ChooseScene: View {
    let t: Double
    var body: some View {
        let ticks = [1.7, 3.1, 4.5], k = ticks.map { ease(t, $0, $0 + 0.2) }, v = ticks.map { 1 - ease(t, $0 + 0.15, $0 + 0.6) }
        let apps = [("cloud.fill", L("云盘")), ("music.note", L("音乐")), ("arrow.down.circle", L("下载")), ("bell.fill", L("提醒"))]
        ZStack(alignment: .topLeading) {
            Bar(k: 1.1, items: [.init(symbol: "battery.75percent"), .init(symbol: "wifi"), .init(symbol: "bell.fill"), .init(symbol: Bar.dots), .init(symbol: "arrow.down.circle", v: v[2]), .init(symbol: "music.note", v: v[1]), .init(symbol: "cloud.fill", v: v[0])])
            Panel(w: 300, h: 212) {
                VStack(spacing: 0) {
                    HStack { Text(L("收起图标")).font(.system(size: 14, weight: .semibold)); Spacer(); Capsule().fill(Ink.seal).frame(width: 36, height: 20).overlay(Circle().fill(.white).padding(2), alignment: .trailing) }.padding(.horizontal, 16).frame(height: 44)
                    Divider()
                    ForEach(apps.indices, id: \.self) { n in
                        HStack(spacing: 10) {
                            let on = n < 3 ? k[n] : 0
                            RoundedRectangle(cornerRadius: 4).fill(Ink.seal.opacity(on)).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.black.opacity(0.25 * (1 - on)))).overlay(Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.white).opacity(on)).frame(width: 16, height: 16)
                            Image(systemName: apps[n].0).font(.system(size: 12)).foregroundStyle(Ink.ink).frame(width: 24, height: 24).background(Ink.ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                            Text(apps[n].1).font(.system(size: 14)); Spacer()
                        }.padding(.horizontal, 16).frame(height: 40)
                    }
                    Spacer(minLength: 0)
                }.foregroundStyle(Ink.ink)
            }.offset(x: 130, y: 62)
            Cursor(t: t, path: [(0.4, CGPoint(x: 400, y: 280)), (1.5, box(0)), (2.1, box(0)), (2.9, box(1)), (3.5, box(1)), (4.3, box(2)), (5.0, box(2)), (6.0, CGPoint(x: 330, y: 278))], clicks: ticks)
        }
    }
    private func box(_ n: Int) -> CGPoint { CGPoint(x: 154, y: 127 + 40 * CGFloat(n)) }
}

/// ⌘ 拖动一个图标到三个点左边，然后收起、展开：右边不动。
private struct ArrangeScene: View {
    let t: Double
    var body: some View {
        let grab = 1.9, drop = 4.1, hide = 5.7, show = 7.4, p = ease(t, grab + 0.2, drop - 0.1)
        let v = 1 - ease(t, hide, hide + 0.45) + ease(t, show, show + 0.45), lift = ease(t, grab - 0.1, grab + 0.1) * (1 - ease(t, drop, drop + 0.2)), key = ease(t, 0.9, 1.2) * (1 - ease(t, drop + 0.2, drop + 0.5))
        let s = Bar.slot(), from = Bar.right - 2.5 * s, to = Bar.right - 4.5 * s, x = mix(from, to, p)
        // 被越过的图标依次让出位置。
        let bell = Bar.right - 3.5 * s + s * ease(Double(from - x), Double(s) * 0.3, Double(s) * 0.8), dots = Bar.right - 4.5 * s + s * ease(Double(from - x), Double(s) * 1.3, Double(s) * 1.9)
        ZStack(alignment: .topLeading) {
            Bar(items: [.init(symbol: "battery.75percent"), .init(symbol: "wifi"), .init(symbol: "bell.fill", x: bell), .init(symbol: Bar.dots, x: dots), .init(symbol: "cloud.fill", v: t < drop ? 1 : v, x: t < hide ? x : nil, lift: lift), .init(symbol: "music.note", v: v), .init(symbol: "arrow.down.circle", v: v)])
            HStack(spacing: 10) {
                Text(verbatim: "⌘").font(.system(size: 26, weight: .medium)).foregroundStyle(lift > 0.5 ? .white : Ink.ink).frame(width: 54, height: 48).background(lift > 0.5 ? Ink.seal : Ink.paper, in: RoundedRectangle(cornerRadius: 11)).overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Ink.line)).shadow(color: .black.opacity(0.18), radius: 4, y: 3 - 2 * lift)
                Text(L("按住再拖")).font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.ink)
            }.fixedSize().opacity(key).position(x: 280, y: 215)
            Text(L("右边完全不动")).font(.system(size: 15, weight: .medium)).foregroundStyle(Ink.ink).fixedSize().padding(.horizontal, 14).padding(.vertical, 8).background(.white.opacity(0.75), in: Capsule()).opacity(ease(t, hide + 0.3, hide + 0.6) * (1 - ease(t, 8.8, 9.1))).position(x: 280, y: 215)
            Cursor(t: t, path: [(0.6, CGPoint(x: 300, y: 170)), (1.7, CGPoint(x: from, y: 28)), (grab + 0.2, CGPoint(x: from, y: 30)), (drop - 0.1, CGPoint(x: to, y: 30)), (4.5, CGPoint(x: to, y: 30)), (5.4, CGPoint(x: Bar.right - 3.5 * s, y: 28))], clicks: [grab, hide, show])
        }
    }
}

/// 安装包窗口：把图标拖到 Applications。
private struct InstallScene: View {
    let t: Double
    var body: some View {
        let grab = 1.3, drop = 2.9, p = ease(t, grab + 0.1, drop), gone = ease(t, drop, drop + 0.25)
        let a = CGPoint(x: 185, y: 145), b = CGPoint(x: 375, y: 145), at = CGPoint(x: mix(a.x, b.x, p), y: mix(a.y, b.y, p))
        ZStack(alignment: .topLeading) {
            Panel(w: 400, h: 212) {
                VStack(spacing: 0) {
                    HStack(spacing: 7) { ForEach(0..<3, id: \.self) { _ in Circle().fill(Ink.ink.opacity(0.15)).frame(width: 11, height: 11) }; Spacer(); Text(verbatim: "Ellide").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.ink); Spacer(); Color.clear.frame(width: 47, height: 1) }.padding(.horizontal, 14).frame(height: 36)
                    Divider(); Spacer()
                }
            }.offset(x: 80, y: 44)
            Image(systemName: "arrow.right").font(.system(size: 26, weight: .light)).foregroundStyle(Ink.soft).position(x: 280, y: 145)
            Image(systemName: "folder.fill").font(.system(size: 66)).foregroundStyle(Color(red: 0.5, green: 0.58, blue: 0.66)).scaleEffect(1 + 0.08 * ease(t, 2.4, drop) * (1 - gone)).position(b)
            AppIcon(size: 84).opacity(0.35 * ease(t, grab, grab + 0.2) + (t > drop ? 0.65 * gone : 0)).position(a)
            AppIcon(size: 84).scaleEffect(1 - 0.6 * gone).opacity(1 - gone).position(at)
            Group { Text(verbatim: "Ellide").position(x: a.x, y: 204); Text(verbatim: "Applications").position(x: b.x, y: 204) }.font(.system(size: 13)).foregroundStyle(Ink.ink)
            Cursor(t: t, path: [(0.3, CGPoint(x: 260, y: 270)), (1.1, CGPoint(x: a.x + 10, y: a.y + 8)), (grab + 0.1, CGPoint(x: a.x + 10, y: a.y + 8)), (drop, CGPoint(x: b.x + 10, y: b.y + 8))], clicks: [grab, drop])
        }
    }
}

/// 被拦下 → 系统设置里放行。
private struct OpenAnywayScene: View {
    let t: Double
    var body: some View {
        let ok = 2.2, allow = 5.6, alert = ease(t, 0.2, 0.5) * (1 - ease(t, ok + 0.1, ok + 0.35)), pane = ease(t, ok + 0.4, ok + 0.8)
        ZStack(alignment: .topLeading) {
            Panel(w: 260, h: 204, r: 16) {
                VStack(spacing: 10) {
                    AppIcon(size: 58)
                    Text(L("未打开“Ellide”")).font(.system(size: 14, weight: .semibold)); Text(L("Apple 无法验证它。")).font(.system(size: 12)).foregroundStyle(Ink.soft)
                    HStack { Pill(text: L("移到废纸篓"), w: 110); Pill(text: L("完成"), w: 110, main: true, press: pressed(t, ok)) }.padding(.top, 4)
                }.foregroundStyle(Ink.ink)
            }.opacity(alert).offset(x: 150, y: 46)
            Panel(w: 440, h: 214) {
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(0..<6, id: \.self) { n in
                            HStack(spacing: 7) {
                                RoundedRectangle(cornerRadius: 4).fill(n == 3 ? .white : Ink.ink.opacity(0.14)).frame(width: 14, height: 14)
                                if n == 3 { Text(L("隐私与安全性")).font(.system(size: 11, weight: .medium)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7) } else { Capsule().fill(Ink.ink.opacity(0.1)).frame(width: [60, 44, 70, 0, 52, 64][n], height: 7) }
                            }.padding(.horizontal, 7).frame(width: 124, height: 20, alignment: .leading).background(n == 3 ? Ink.ink : .clear, in: RoundedRectangle(cornerRadius: 6))
                        }
                    }.padding(12).frame(width: 148, height: 214).background(Ink.ink.opacity(0.04))
                    Divider()
                    VStack(alignment: .leading, spacing: 14) {
                        Text(L("安全性")).font(.system(size: 14, weight: .semibold))
                        VStack(alignment: .leading, spacing: 12) {
                            Text(L("已阻止“Ellide”，以保护你的 Mac。")).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                            HStack { Spacer(); Pill(text: L("仍要打开"), w: 116, main: true, press: pressed(t, allow)) }
                        }.padding(12).background(Ink.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 9))
                        Spacer(minLength: 0)
                    }.padding(16).foregroundStyle(Ink.ink)
                }.clipShape(RoundedRectangle(cornerRadius: 12))
            }.scaleEffect(0.96 + 0.04 * pane).opacity(pane).offset(x: 60, y: 44)
            Cursor(t: t, path: [(0.8, CGPoint(x: 420, y: 270)), (2.0, CGPoint(x: 340, y: 219)), (3.6, CGPoint(x: 340, y: 219)), (5.1, CGPoint(x: 410, y: 157))], clicks: [ok, allow])
        }
    }
}
