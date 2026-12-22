import AppKit
import EllideCore

/// 菜单栏上的三个点。左键是唯一的开关：收起，或者让真正的图标回到菜单栏。
/// 展开后一直保持，直到再点一次；点其他图标、过多久都不会自己收回。
@MainActor final class DotsItem: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength), model: Model
    private let openSettings: () -> Void, openIntro: () -> Void

    init(model: Model, openSettings: @escaping () -> Void, openIntro: @escaping () -> Void) {
        self.model = model; self.openSettings = openSettings; self.openIntro = openIntro
        super.init()
        item.autosaveName = "ellide"
        item.button?.target = self; item.button?.action = #selector(clicked); item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        update()
    }

    func update() {
        let bad = model.message != nil || model.access == .needed
        let text = bad ? L("留白需要处理，点按查看") : model.collapsed ? L("已收起 \(model.hiddenCount) 个图标，点按展开") : L("已展开，点按收起")
        let i = NSImage(systemSymbolName: bad ? "exclamationmark.triangle" : "ellipsis", accessibilityDescription: text)
        i?.isTemplate = true; item.button?.image = i; item.button?.toolTip = text
    }

    @objc private func clicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true { showMenu() } else { toggle() }
    }
    func toggle() {
        guard model.access == .ok, model.message == nil, !model.settings.hidden.isEmpty else { openSettings(); return }
        model.setCollapsed(!model.collapsed)
        if model.message != nil { openSettings() }
    }
    private func showMenu() {
        let m = NSMenu()
        m.addItem(withTitle: L("设置…"), action: #selector(settings), keyEquivalent: ",").target = self
        m.addItem(withTitle: L("使用介绍"), action: #selector(intro), keyEquivalent: "").target = self
        m.addItem(withTitle: L("图标没有变化？重启菜单栏"), action: #selector(restart), keyEquivalent: "").target = self
        m.addItem(.separator())
        m.addItem(withTitle: L("退出留白"), action: #selector(NSApplication.terminate), keyEquivalent: "q")
        item.menu = m; item.button?.performClick(nil); item.menu = nil
    }
    @objc private func settings() { openSettings() }
    @objc private func intro() { openIntro() }
    @objc private func restart() { model.restartMenuBar() }
}
