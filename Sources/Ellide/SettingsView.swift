import EllideCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: Model
    let showIntro: () -> Void
    @State private var query = ""
    @State private var opened = Date()
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: Binding(get: { model.collapsed }, set: { model.setCollapsed($0) })) {
                    VStack(alignment: .leading, spacing: 2) { Text(L("收起图标")).font(.title3.weight(.semibold)); Text(subtitle).font(.callout).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading)
                }.toggleStyle(.switch).controlSize(.large).disabled(model.access == .needed)
                HStack {
                    VStack(alignment: .leading, spacing: 2) { Text(L("自动收起")); if model.settings.autoHide > 0 { Text(L("从鼠标离开菜单栏算起，打开的菜单关上以后才会收")).font(.callout).foregroundStyle(.secondary) } }
                    Spacer()
                    Picker(L("自动收起"), selection: Binding(get: { model.settings.autoHide }, set: { model.setAutoHide($0) })) {
                        ForEach(Set(IdleTimer.choices + [model.settings.autoHide]).sorted(), id: \.self) { Text(Self.delay($0)).tag($0) }
                    }.labelsHidden().fixedSize()
                }.disabled(model.access == .needed)
                if let r = model.rival { notice(L("\(r.localizedName ?? "?") 正在运行，两个工具会互相影响。"), L("退出它")) { model.quitRival() } }
                if let m = model.message { notice(m, nil) {} }
            }.padding(16)
            Divider()
            if model.method == .spacer { arrangeCard } else if model.access == .needed { accessCard } else { list }
            Divider()
            if model.method == .switches { Text(L("按住 ⌘ 可以拖动菜单栏上的图标。把要收起的图标拖到三个点左边，展开和收起时，右边的图标就完全不动。")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 12) }
            HStack {
                Toggle(L("登录时打开"), isOn: Binding(get: { model.loginItem }, set: { model.setLoginItem($0) })).toggleStyle(.checkbox)
                Spacer()
                Button(L("使用介绍"), action: showIntro).buttonStyle(.link)
                LanguagePicker(model: model)
            }.padding(.horizontal, 16).padding(.vertical, 12)
        }
        .frame(width: 440, height: model.method == .spacer ? 520 : 620)
    }

    private static func delay(_ s: Int) -> String { s == 0 ? L("从不") : s < 60 ? L("\(s) 秒后") : L("\(s / 60) 分钟后") }
    private var subtitle: String {
        if model.access == .needed { return L("需要先授权一次") }
        if model.method == .spacer { return model.collapsed ? L("三个点左边的都已收起，点三个点展开") : L("图标都在菜单栏里") }
        if model.settings.hidden.isEmpty { return L("在下面勾选要收进三个点的应用") }
        return model.collapsed ? L("已收起 \(model.hiddenCount) 个，点三个点展开") : L("图标都在菜单栏里")
    }
    private func notice(_ text: String, _ button: String?, _ action: @escaping () -> Void) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).accessibilityHidden(true)
            Text(text).font(.callout).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let button { Button(button, action: action) }
        }.padding(10).background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
    private var accessCard: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "folder.badge.gearshape").font(.system(size: 40)).foregroundStyle(.secondary).accessibilityHidden(true)
            Text(L("允许留白切换菜单栏开关")).font(.headline)
            Text(L("留白用的是系统自带的「允许在菜单栏中显示」开关，需要访问控制中心的设置文件夹。接下来的选择框里文件夹已经选好，直接点「允许访问」。")).multilineTextAlignment(.center).foregroundStyle(.secondary).frame(maxWidth: 330)
            Button(L("选择文件夹…")) { model.requestAccess() }.buttonStyle(.borderedProminent).controlSize(.large)
            Spacer()
        }.frame(maxWidth: .infinity)
    }
    /// macOS 15：没有勾选清单，位置就是选择。
    private var arrangeCard: some View {
        VStack(spacing: 14) {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { c in
                IntroStage(step: .arrange, t: still ? IntroStep.arrange.still : max(0, c.date.timeIntervalSince(opened)).truncatingRemainder(dividingBy: IntroStep.arrange.duration))
            }.scaleEffect(408 / IntroStage.size.width).frame(width: 408, height: 408 / IntroStage.size.width * IntroStage.size.height).clipShape(RoundedRectangle(cornerRadius: 10))
            Text(L("按住 ⌘，把图标拖到三个点左边")).font(.headline)
            Text(L("左边的由三个点收起和展开，右边的一直显示。新打开的应用，图标通常会出现在左边；没看到时，点三个点展开。")).font(.callout).multilineTextAlignment(.center).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }.id(model.settings.language).padding(16).frame(maxWidth: .infinity)
    }
    private var list: some View {
        let found = model.rows.filter { $0.search.matches(query) }
        return VStack(spacing: 0) {
            TextField(L("搜索应用，支持拼音和首字母"), text: $query).textFieldStyle(.roundedBorder).padding(.horizontal, 16).padding(.vertical, 10)
            List {
                section(L("收进三个点"), found.filter { model.settings.hidden.contains($0.id) })
                section(L("还在菜单栏里"), found.filter { !model.settings.hidden.contains($0.id) })
                if found.isEmpty { Text(L("没有找到。打开应用，它的图标出现在菜单栏以后，就会列在这里。")).foregroundStyle(.secondary) }
                if query.isEmpty && model.unmanaged > 0 { Text(L("另有 \(model.unmanaged) 个系统条目无法识别，留白不会改动。")).font(.callout).foregroundStyle(.secondary) }
            }
        }
    }
    @ViewBuilder private func section(_ title: String, _ rows: [Row]) -> some View {
        if !rows.isEmpty { Section(title) { ForEach(rows, content: line) } }
    }
    private func line(_ row: Row) -> some View {
        Toggle(isOn: Binding(get: { model.settings.hidden.contains(row.id) }, set: { model.setHidden(row.id, $0) })) {
            HStack(spacing: 8) {
                RowIcon(source: row.icon).frame(width: 22, height: 22).accessibilityHidden(true)
                Text(row.name).lineLimit(1)
                Spacer()
                if row.state == .offByUser { Text(L("已在系统设置中关闭")).font(.callout).foregroundStyle(.secondary) }
                else if model.settings.hidden.contains(row.id) && !row.running { Text(L("没有运行")).font(.callout).foregroundStyle(.secondary) }
            }
        }
        .toggleStyle(.checkbox).disabled(row.state == .offByUser && !model.settings.hidden.contains(row.id))
        .help(row.state == .offByUser ? L("这是你自己在「系统设置 → 菜单栏」里关掉的，留白不会改动") : row.id)
    }
}

/// 语言名称始终用它自己的文字写，看不懂当前界面的人也能找到。
struct LanguagePicker: View {
    @ObservedObject var model: Model
    var body: some View {
        Picker(L("语言"), selection: Binding(get: { model.settings.language ?? "" }, set: { model.setLanguage($0.isEmpty ? nil : $0) })) {
            Text(L("跟随系统")).tag("")
            ForEach(Language.all, id: \.0) { Text($0.1).tag($0.0) }
        }.labelsHidden().fixedSize().accessibilityLabel(L("语言"))
    }
}
