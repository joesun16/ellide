import AppKit
import EllideCore

/// 菜单栏上的三个点。左键是开关：收起，或者让真正的图标回到菜单栏。
/// 展开后一直保持，点其他图标不会收回；用户选了「自动收起」时，菜单栏空闲够久才收。
@MainActor final class DotsItem: NSObject {
    private let item: NSStatusItem, model: Model
    private let openSettings: () -> Void, openIntro: () -> Void, gap = Gap()
    private lazy var autoHide = AutoHide { [weak self] in appendLog("menu bar idle"); self?.model.setCollapsed(true) }

    init(model: Model, openSettings: @escaping () -> Void, openIntro: @escaping () -> Void) {
        self.model = model; self.openSettings = openSettings; self.openIntro = openIntro
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        item.autosaveName = Gap.dotsName
        item.button?.target = self; item.button?.action = #selector(clicked); item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        update()
    }

    func update() {
        let bad = model.message != nil || model.access == .needed
        let text = bad ? L("留白需要处理，点按查看") : model.collapsed ? model.method == .spacer ? L("已收起，点按展开") : L("已收起 \(model.hiddenCount) 个图标，点按展开") : L("已展开，点按收起")
        let i = NSImage(systemSymbolName: bad ? "exclamationmark.triangle" : "ellipsis", accessibilityDescription: text)
        i?.isTemplate = true; item.button?.image = i; item.button?.toolTip = text
        if model.method == .spacer { place() }
        autoHide.run(model.autoHideDelay)
    }

    /// 按位置收起：让空白项和总开关一致。
    private func place() {
        if !model.collapsed { gap.hide() } else if !gap.isOn { Task { if await !gap.show(leftOf: item) { model.spacerFailed() } } }
    }
    func screensChanged() { gap.resize() }

    @objc private func clicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true { showMenu() } else { toggle() }
    }
    func toggle() {
        guard model.access == .ok, model.message == nil || model.method == .spacer, model.method == .spacer || !model.settings.hidden.isEmpty else { openSettings(); return }
        model.setCollapsed(!model.collapsed)
        if model.message != nil { openSettings() }
    }
    private func showMenu() {
        let m = NSMenu()
        m.addItem(withTitle: L("设置…"), action: #selector(settings), keyEquivalent: ",").target = self
        m.addItem(withTitle: L("使用介绍"), action: #selector(intro), keyEquivalent: "").target = self
        if model.method == .switches { m.addItem(withTitle: L("图标没有变化？重启菜单栏"), action: #selector(restart), keyEquivalent: "").target = self }
        m.addItem(.separator())
        m.addItem(withTitle: L("退出留白"), action: #selector(NSApplication.terminate), keyEquivalent: "q")
        item.menu = m; item.button?.performClick(nil); item.menu = nil
    }
    @objc private func settings() { openSettings() }
    @objc private func intro() { openIntro() }
    @objc private func restart() { model.restartMenuBar() }
}
