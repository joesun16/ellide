import AppKit
import EllideCore
import ServiceManagement

struct Row: Identifiable {
    enum State { case shown, hidden, offByUser }  // offByUser：用户自己在系统设置里关掉的
    let id: String, name: String, icon: NSImage, running: Bool, state: State, members: [String], search: AppSearch
}

@MainActor final class Model: ObservableObject {
    enum Access { case needed, ok }
    @Published private(set) var access = Access.needed
    @Published private(set) var rows: [Row] = []
    @Published private(set) var unmanaged = 0
    @Published private(set) var settings: EllideCore.Settings
    @Published private(set) var rival: NSRunningApplication?
    @Published private(set) var loginItem = false
    @Published var message: String?
    var onChange: () -> Void = {}

    private let engine: SwitchEngine?
    private var observers: [Any] = [], known: [pid_t: String] = [:], registered: Set<String> = []
    private var looks: [String: (String, NSImage, AppSearch)] = [:]

    init(store: () throws -> ListStore = { try SystemListStore() }) {
        let saved = EllideCore.Settings.load(Paths.settings); settings = saved; Language.use(saved.language)
        do { engine = SwitchEngine(store: try store(), journal: Journal(url: Paths.journal), protected: [Paths.appID], log: appendLog) }
        catch { engine = nil; message = error.localizedDescription }
    }

    var collapsed: Bool { settings.collapsed }
    var hiddenCount: Int { rows.filter { $0.state == .hidden && $0.running }.count }

    // MARK: 启动与监听

    func start() {
        if Journal(url: Paths.journal).exists { appendLog("found a recovery record from last time, reconciling") }
        refresh(); if access == .ok { sync() }
        let ws = NSWorkspace.shared
        known = Self.processes()
        // 纯菜单栏应用启动时系统不发启动通知，所以直接观察进程列表。
        observers.append(ws.observe(\.runningApplications) { [weak self] _, _ in DispatchQueue.main.async { self?.processesChanged() } })
        for n in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            observers.append(ws.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self?.recheck() }
            })
        }
    }

    private func processesChanged() {
        let now = Self.processes(), new = Set(now.filter { known[$0.key] == nil }.values), gone = Set(known.filter { now[$0.key] == nil }.values)
        known = now
        // 系统里随时有进程进出，只有列表里的应用变化时才重新读取。
        guard !new.union(gone).isDisjoint(with: settings.hidden.union(registered).union(Self.rivalIDs)) else { return }
        refresh()
        guard !new.isDisjoint(with: settings.hidden.union(rows.filter { settings.hidden.contains($0.id) }.flatMap(\.members))) else { return }
        // 收起时有勾选的应用启动：系统要过几秒才登记它的图标，分三次检查。
        [1.0, 3, 10].forEach { d in after(d) { [weak self] in self?.recheck() } }
    }
    private static func processes() -> [pid_t: String] {
        Dictionary(NSWorkspace.shared.runningApplications.compactMap { a in a.bundleIdentifier.map { (a.processIdentifier, $0) } }, uniquingKeysWith: { a, _ in a })
    }
    private func after(_ s: Double, _ f: @escaping @MainActor () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + s) { MainActor.assumeIsolated(f) } }

    /// 实际状态和设置不一致时（例如系统重新登记了某个应用）重新对齐。
    func recheck() {
        refresh()
        if access == .ok, collapsed, rows.contains(where: { settings.hidden.contains($0.id) && $0.state == .shown }) { sync() }
    }

    // MARK: 读取与落实

    func refresh() {
        loginItem = SMAppService.mainApp.status == .enabled
        let apps = NSWorkspace.shared.runningApplications
        rival = apps.first { a in Self.rivalIDs.contains(a.bundleIdentifier ?? "") || (a.localizedName.map { $0.hasPrefix("Bartender") || Self.rivalNames.contains($0) } ?? false) }
        guard let engine else { return }
        do {
            let list = try engine.list(), owned = (try? engine.owned()) ?? [], running = Set(apps.compactMap(\.bundleIdentifier)).union(Self.samples.keys)
            registered = Set(list.apps.flatMap(\.members))
            access = .ok; unmanaged = list.unmanaged
            rows = list.apps.filter { $0.id != Paths.appID && $0.isListed(running: running, chosen: settings.hidden.union(owned)) }.map { a in
                let l = look(a.id), members = a.members
                return Row(id: a.id, name: l.0, icon: l.1, running: !running.isDisjoint(with: members), state: a.allowed ? .shown : owned.contains(a.id) ? .hidden : .offByUser, members: members, search: l.2)
            }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        } catch EllideError.noAccess { access = .needed } catch { message = error.localizedDescription }
        onChange()
    }
    private static let rivalIDs: Set<String> = ["com.surteesstudios.Bartender", "com.jordanbaird.Ice", "com.dwarvesv.minimalbar"]
    private static let rivalNames: Set<String> = ["Thaw", "Punkto", "Ice", "Hidden Bar", "Barbee", "Dimble", "CapyBar", "Brow"]

    /// 界面演示用的示例应用：标识 → 名称和符号。正式运行时是空的。
    static var samples: [String: (name: () -> String, symbol: String)] = [:]

    private func look(_ id: String) -> (String, NSImage, AppSearch) {
        if let s = Self.samples[id] { return (s.name(), NSImage(systemSymbolName: s.symbol, accessibilityDescription: nil) ?? NSImage(), AppSearch(name: s.name(), id: id)) }
        if let l = looks[id] { return l }
        guard let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return (id, NSWorkspace.shared.icon(for: .applicationBundle), AppSearch(name: id, id: id)) }
        let name = FileManager.default.displayName(atPath: u.path).replacingOccurrences(of: ".app", with: "")
        let l = (name, NSWorkspace.shared.icon(forFile: u.path), AppSearch(name: name, id: id)); looks[id] = l; return l
    }

    @discardableResult private func attempt(_ what: String, _ f: (SwitchEngine) throws -> Void) -> Bool {
        guard let engine else { return false }
        defer { refresh() }
        do { try f(engine); message = nil; return true }
        catch { if case EllideError.noAccess = error { access = .needed }; message = error.localizedDescription; appendLog("\(what) failed: \(error.localizedDescription)"); return false }
    }
    @discardableResult private func sync() -> Bool {
        attempt("reconcile") { [settings] e in if settings.collapsed { try e.apply(hidden: settings.hidden) } else { try e.restoreAll(fallback: settings.hidden) } }
    }
    private func save() { do { try settings.save(Paths.settings) } catch { message = L("设置没有保存成功：\(error.localizedDescription)") } }

    /// macOS 的菜单栏进程偶尔会卡住：开关改了，屏幕不变。只在用户要求时重启它，菜单栏会闪一下，由系统自动重新打开。
    func restartMenuBar() {
        guard let agent = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.MenuBarAgent").first else { return }
        appendLog("user restarted the menu bar"); kill(agent.processIdentifier, SIGTERM)
        after(4) { [weak self] in self?.recheck() }
    }

    // MARK: 用户操作

    func setHidden(_ id: String, _ on: Bool) {
        if on { settings.hidden.insert(id) } else { settings.hidden.remove(id) }
        save(); if collapsed { sync() } else { onChange() }
    }
    /// 总开关。关掉时恢复所有图标，恢复记录损坏时也能用。
    func setCollapsed(_ on: Bool) {
        appendLog(on ? "collapse" : "expand"); settings.collapsed = on
        if !sync(), on { let why = message; settings.collapsed = false; sync(); message = why }
        save(); onChange()
    }
    /// 退出前恢复所有图标，但记住总开关，下次打开接着用。
    func restoreForQuit() -> Bool {
        guard Journal(url: Paths.journal).exists else { return true }
        return attempt("restore on quit") { [settings] in try $0.restoreAll(fallback: settings.hidden) }
    }

    func setLanguage(_ code: String?) { Language.use(code); settings.language = code; save(); refresh() }
    /// 只在第一次使用时自动播放；从旧版升级、已经设置好的不打扰。
    var needsIntro: Bool { !settings.introSeen && (access == .needed || settings.hidden.isEmpty) }
    func finishIntro() { if !settings.introSeen { settings.introSeen = true; save() } }

    func requestAccess() {
        let p = NSOpenPanel()
        p.message = L("直接点右下角「允许访问」。留白只需要这一个文件夹，用来切换「允许在菜单栏中显示」的开关。")
        p.prompt = L("允许访问"); p.canChooseDirectories = true; p.canChooseFiles = false; p.directoryURL = SystemListStore.folder
        NSApp.activate(ignoringOtherApps: true)
        guard p.runModal() == .OK, let u = p.url else { return }
        guard u.standardizedFileURL == SystemListStore.folder.standardizedFileURL else { message = L("选错了文件夹。请保持默认选中的 group.com.apple.controlcenter，直接点「允许访问」。"); return }
        message = nil; refresh(); if access == .ok { sync() } else { message = L("系统仍然拒绝访问，请再试一次。") }
    }
    func setLoginItem(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            message = SMAppService.mainApp.status == .requiresApproval ? L("请在「系统设置 → 通用 → 登录项」里允许留白。") : nil
        } catch { message = L("登录时打开没有设置成功：\(error.localizedDescription)") }
        loginItem = SMAppService.mainApp.status == .enabled
    }
    func quitRival() { rival?.terminate(); after(1.5) { [weak self] in self?.recheck() } }
}
