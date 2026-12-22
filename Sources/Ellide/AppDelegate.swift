import AppKit
import EllideCore
import SwiftUI

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let model: Model
    private let keeper = GuardKeeper(), demo: Bool
    private var dots: DotsItem!, window: NSWindow?, signals: [DispatchSourceSignal] = []
    init(model: Model, demo: Bool = false) { self.model = model; self.demo = demo }

    func applicationDidFinishLaunching(_ n: Notification) {
        if !demo, let other = NSRunningApplication.runningApplications(withBundleIdentifier: Paths.appID).first(where: { $0.processIdentifier != getpid() && !$0.isTerminated && $0.bundleURL == Bundle.main.bundleURL && $0.launchDate != nil }) {
            other.activate(); exit(0)
        }
        ProcessInfo.processInfo.disableSuddenTermination()  // 关机、注销时要先恢复图标
        appendLog("start \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "?"), \(ProcessInfo.processInfo.operatingSystemVersionString)")
        for s in [SIGTERM, SIGINT] { on(s) { NSApp.terminate(nil) } }
        #if DEBUG
        on(SIGUSR1) { [weak self] in self?.dots.toggle() }
        #endif

        dots = DotsItem(model: model) { [weak self] in self?.showSettings() }
        model.onChange = { [weak self] in self?.dots.update() }
        if !demo { keeper.start() }
        model.start(); dots.update()
        if demo || model.access == .needed || model.settings.hidden.isEmpty { showSettings() }
    }
    private func on(_ s: Int32, _ f: @escaping () -> Void) {
        signal(s, SIG_IGN); let d = DispatchSource.makeSignalSource(signal: s, queue: .main); d.setEventHandler(handler: f); d.resume(); signals.append(d)
    }

    @objc private func showSettings() {
        model.refresh()
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
            w.title = L("留白"); w.styleMask = [.titled, .closable, .miniaturizable]; w.isReleasedWhenClosed = false; w.center(); window = w
        }
        NSApp.activate(ignoringOtherApps: true); window?.makeKeyAndOrderFront(nil)
    }
    /// 菜单栏太满、看不到三个点时，再次打开留白就能进入设置。
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { showSettings(); return false }
    func applicationDidBecomeActive(_ n: Notification) { if window?.isVisible == true { model.refresh() } }

    func applicationShouldTerminate(_ a: NSApplication) -> NSApplication.TerminateReply {
        if !model.restoreForQuit() {
            let al = NSAlert(); al.messageText = L("图标没有全部恢复")
            al.informativeText = L("现在退出，收起的图标会继续隐藏。你可以稍后重新打开留白，或在「系统设置 → 菜单栏」里手动打开它们。")
            al.addButton(withTitle: L("取消")); al.addButton(withTitle: L("仍然退出"))
            NSApp.activate(ignoringOtherApps: true)
            if al.runModal() == .alertFirstButtonReturn { return .terminateCancel }
        }
        keeper.stop(); appendLog("quit"); return .terminateNow
    }
}
