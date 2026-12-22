import Foundation
import Testing
@testable import EllideCore

private struct Boom: Error {}
private func plist(_ x: Any) -> Data { try! PropertyListSerialization.data(fromPropertyList: x, format: .binary, options: 0) }
private func key(_ id: String) -> [String: Any] { ["bundle": ["_0": id]] }
private final class Rig {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ellide-\(UUID())"), store: MemoryListStore
    var journal: Journal { Journal(url: dir.appendingPathComponent("j.json")) }
    init(_ a: [(String, Bool)]) { store = MemoryListStore(apps: a); try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) }
    /// 每次新建引擎，相当于进程重启后重新读磁盘。
    var engine: SwitchEngine { SwitchEngine(store: store, journal: journal, protected: ["me"]) }
    var states: [String: Bool] { try! MenuBarList(data: store.data).states }
    deinit { try? FileManager.default.removeItem(at: dir) }
}

// MARK: 收起与恢复

@Test func 收起后恢复到原样() throws {
    let r = Rig([("a", true), ("b", true), ("c", true)]), before = r.states
    #expect(try r.engine.apply(hidden: ["a", "b"]).hidden == ["a", "b"])
    #expect(r.states == ["a": false, "b": false, "c": true]); #expect(try r.journal.load() == ["a", "b"])
    try r.engine.restoreAll(); #expect(r.states == before); #expect(!r.journal.exists)
}
@Test func 用户自己关掉的图标不接管() throws {
    let r = Rig([("a", true), ("off", false)])
    try r.engine.apply(hidden: ["a", "off"]); #expect(try r.journal.load() == ["a"])
    try r.engine.restoreAll(); #expect(r.states == ["a": true, "off": false])
}
@Test func 永不收起自己() throws {
    let r = Rig([("me", true), ("a", true)]); try r.engine.apply(hidden: ["me", "a"]); try r.engine.set("me", hidden: true); #expect(r.states["me"] == true)
}
@Test func 取消勾选只恢复那一个() throws {
    let r = Rig([("a", true), ("b", true)]); try r.engine.apply(hidden: ["a", "b"]); let c = try r.engine.apply(hidden: ["b"])
    #expect(c.shown == ["a"] && c.hidden.isEmpty); #expect(r.states == ["a": true, "b": false]); #expect(try r.journal.load() == ["b"])
}
@Test func 单独切换不影响其他应用() throws {
    let r = Rig([("a", true), ("b", true), ("off", false)]); try r.engine.apply(hidden: ["a", "b"])
    try r.engine.set("a", hidden: false); #expect(r.states == ["a": true, "b": false, "off": false]); #expect(try r.journal.load() == ["b"])
    try r.engine.set("a", hidden: true); #expect(r.states == ["a": false, "b": false, "off": false]); #expect(try r.journal.load() == ["a", "b"])
    try r.engine.set("off", hidden: false); #expect(r.states["off"] == false)
    try r.engine.restoreAll(); #expect(r.states == ["a": true, "b": true, "off": false])
}
@Test func 目标已满足时不写入() throws {
    let r = Rig([("a", true)]); try r.engine.apply(hidden: ["a"]); let n = r.store.writes; try r.engine.apply(hidden: ["a"]); #expect(r.store.writes == n)
}

// MARK: 中途出错

@Test func 写入前后崩溃都能复原() throws {
    for landed in [false, true] {
        let r = Rig([("a", true), ("b", true)])
        r.store.onWrite = { [unowned s = r.store] d in if landed { s.data = d }; throw Boom() }
        #expect(throws: Boom.self) { try r.engine.apply(hidden: ["a"]) }
        #expect(try r.journal.load() == ["a"]); r.store.onWrite = nil
        try r.engine.restoreAll(); #expect(r.states == ["a": true, "b": true]); #expect(!r.journal.exists)
    }
}
@Test func 恢复时崩溃_再次恢复成功() throws {
    let r = Rig([("a", true)]); try r.engine.apply(hidden: ["a"])
    r.store.onWrite = { _ in throw Boom() }; #expect(throws: Boom.self) { try r.engine.restoreAll() }
    r.store.onWrite = nil; #expect(r.journal.exists); try r.engine.restoreAll(); #expect(r.states == ["a": true])
}
@Test func 记录无法保存时不改系统() throws {
    let r = Rig([("a", true)]), e = SwitchEngine(store: r.store, journal: Journal(url: URL(fileURLWithPath: "/dev/null/x/j.json")))
    #expect(throws: (any Error).self) { try e.apply(hidden: ["a"]) }; #expect(r.store.writes == 0)
}
@Test func 记录损坏_拒绝收起_可用勾选列表恢复() throws {
    let r = Rig([("a", true), ("b", true)]); try r.engine.apply(hidden: ["a"]); try Data("坏".utf8).write(to: r.journal.url); let n = r.store.writes
    #expect(throws: EllideError.journalUnreadable) { try r.engine.apply(hidden: ["b"]) }; #expect(r.store.writes == n)
    try r.engine.restoreAll(fallback: ["a"]); #expect(r.states == ["a": true, "b": true]); #expect(!r.journal.exists)
}
@Test func 被别的程序覆盖时重试_一直覆盖则报错并保留记录() throws {
    let r = Rig([("a", true)]); var left = 2
    r.store.onWrite = { [unowned s = r.store] d in left -= 1; return left >= 0 ? s.data : d }
    try r.engine.apply(hidden: ["a"]); #expect(r.states == ["a": false]); #expect(r.store.writes == 3)
    let q = Rig([("a", true)]); q.store.onWrite = { [unowned s = q.store] _ in s.data }
    #expect(throws: EllideError.verifyFailed(["a"])) { try q.engine.apply(hidden: ["a"]) }; #expect(q.journal.exists); #expect(q.store.writes == 3)
}
@Test func 系统新增或移除条目不影响恢复() throws {
    let r = Rig([("a", true), ("b", true)]); try r.engine.apply(hidden: ["a", "b"])
    r.store.data = MemoryListStore(apps: [("b", false), ("new", true)]).data
    try r.engine.restoreAll(); #expect(r.states == ["b": true, "new": true]); #expect(!r.journal.exists)
}
@Test func 随机操作与随机崩溃后总能恢复() throws {
    var g = SystemRandomNumberGenerator()
    for _ in 0..<200 {
        let ids = (0..<8).map { "app\($0)" }, r = Rig(ids.map { ($0, Bool.random(using: &g)) }), before = r.states
        for _ in 0..<12 {
            let k = Int.random(in: 0..<4, using: &g)
            r.store.onWrite = k == 0 ? { _ in throw Boom() } : k == 1 ? { [unowned s = r.store] d in s.data = d; throw Boom() } : nil
            if Bool.random(using: &g) { _ = try? r.engine.apply(hidden: Set(ids.filter { _ in Bool.random(using: &g) })) }
            else { _ = try? r.engine.set(ids.randomElement(using: &g)!, hidden: Bool.random(using: &g)) }
        }
        r.store.onWrite = nil; try r.engine.restoreAll(); #expect(r.states == before); #expect(!r.journal.exists)
    }
}

// MARK: 系统列表格式

@Test func 看不懂的条目和额外字段原样保留() throws {
    let l: [Any] = [["adhocBinary": ["_0": ["relative": "file:///x"]]], ["isAllowed": false, "f": [1, 2]], key("a"), ["isAllowed": true, "blob": Data([0, 255]), "n": 3], key("odd"), ["isAllowed": 1], ["future": 1], ["v": "x"]]
    let list = try MenuBarList(data: plist(l)); #expect(list.unmanaged == 3); #expect(list.apps == [ListedApp(id: "a", allowed: true)])
    let out = try PropertyListSerialization.propertyList(from: list.setting(["a": false, "没有": false, "odd": false]), format: nil) as! [Any]
    var want = l; want[3] = ["isAllowed": false, "blob": Data([0, 255]), "n": 3] as [String: Any]
    #expect(NSArray(array: out).isEqual(to: want))
}
@Test func 读出辅助程序_重复条目一起处理() throws {
    let l: [Any] = [key("a"), ["isAllowed": true, "menuItemLocations": [key("a"), key("a.helper"), key("a.helper"), ["other": 1]]], key("b"), ["isAllowed": false], key("b"), ["isAllowed": true]]
    let list = try MenuBarList(data: plist(l)); #expect(list.apps == [ListedApp(id: "a", allowed: true, helpers: ["a.helper"]), ListedApp(id: "b", allowed: true)])
    let off = try PropertyListSerialization.propertyList(from: list.setting(["b": false]), format: nil) as! [[String: Any]]
    #expect(off[3]["isAllowed"] as? Bool == false && off[5]["isAllowed"] as? Bool == false)
}
@Test func 整体格式不符时拒绝() throws {
    for bad in [Data("x".utf8), plist(["a"]), plist(["k": 1]), plist([key("a"), ["x": 1]] as [Any])] { #expect(throws: EllideError.self) { try MenuBarList(data: bad) } }
    #expect(try MenuBarList(data: plist([Any]())).apps.isEmpty)
}

// MARK: 设置、搜索、面板

@Test func 旧版设置可读_损坏时用上一份() throws {
    let r = Rig([]), u = r.dir.appendingPathComponent("config.json")
    try Data(#"{"autoCollapseSeconds":10,"collapsed":true,"hidden":["a"],"version":1}"#.utf8).write(to: u)
    var s = EllideCore.Settings.load(u); #expect(s.hidden == ["a"] && s.collapsed)
    s.hidden = ["a", "b"]; try s.save(u); #expect(EllideCore.Settings.load(u) == s)
    try Data("坏".utf8).write(to: u); #expect(EllideCore.Settings.load(u).hidden == ["a"])
}
@Test func 搜索支持汉字拼音首字母和应用标识() {
    let s = AppSearch(name: "网易云音乐", id: "com.netease.163music")
    for q in ["", "云音乐", "wangyi", "wyyyl", "163", " WANG YI "] { #expect(s.matches(q)) }; #expect(!s.matches("微信"))
}

@Test func oldConfigsKeepWorkingAndNewFieldsAreSaved() throws {
    let u = FileManager.default.temporaryDirectory.appendingPathComponent("ellide-\(UUID().uuidString)/config.json")
    defer { try? FileManager.default.removeItem(at: u.deletingLastPathComponent()) }
    try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(#"{"collapsed":false,"hidden":["a"]}"#.utf8).write(to: u)  // 0.4.0 写的配置
    var s = EllideCore.Settings.load(u); #expect(s.hidden == ["a"] && !s.collapsed && s.language == nil && !s.introSeen)
    s.language = "en"; s.introSeen = true; try s.save(u); #expect(EllideCore.Settings.load(u) == s)
}

@Test func onlyAppsThatShowInTheMenuBarAreListed() {
    let on = ListedApp(id: "a", allowed: true, helpers: ["a.helper"]), off = ListedApp(id: "a", allowed: false)
    #expect(on.isListed(running: ["a"], chosen: []) && on.isListed(running: ["a.helper"], chosen: []))
    #expect(!on.isListed(running: ["b"], chosen: []))   // 没有运行
    #expect(!off.isListed(running: ["a"], chosen: []))  // 用户自己在系统设置里关掉的
    #expect(on.isListed(running: [], chosen: ["a"]) && off.isListed(running: [], chosen: ["a"]))  // 已勾选的要能取消
}

@Test func 每个系统用对应的收起办法() {
    #expect(EllideCore.Method.suited(to: 15) == .spacer)
    #expect(EllideCore.Method.suited(to: 26) == .switches && EllideCore.Method.suited(to: 27) == .switches)
}

// MARK: 自动收起

@Test func 菜单栏空闲够久才收起() {
    var t = IdleTimer(delay: 60, now: 100), asked = 0
    func tick(_ now: Double, touched: Bool = false, open: Bool = false) -> Bool { t.tick(now: now, touched: touched) { asked += 1; return open } }
    #expect(!tick(159)); #expect(asked == 0)               // 没到时间，不去检查窗口
    #expect(!tick(159.5, touched: true)); #expect(!tick(219))  // 碰过菜单栏，重新计时
    #expect(!tick(220, open: true)); #expect(!tick(279))       // 菜单还开着，重新计时
    #expect(tick(280)); #expect(asked == 2)
}
@Test func 选了从不就不收起() { var t = IdleTimer(delay: 0, now: 0); #expect(!t.tick(now: 1e6, touched: false) { false }) }
@Test func 旧配置默认不自动收起() throws {
    let old = try JSONDecoder().decode(EllideCore.Settings.self, from: Data(#"{"hidden":["a"]}"#.utf8)), bad = try JSONDecoder().decode(EllideCore.Settings.self, from: Data(#"{"autoHide":-5}"#.utf8))
    #expect(old.autoHide == 0 && bad.autoHide == 0)
}
