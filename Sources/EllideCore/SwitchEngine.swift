import Foundation

/// 把「要收起的应用」落实到系统开关。
/// 1. 用户自己在系统设置里关掉的图标，不接管、不打开。
/// 2. 先落盘恢复记录，再改开关，再回读确认；任何时刻被杀掉都能复原。
/// 3. 每次写入都基于刚读到的数据，只改需要改的条目。
public final class SwitchEngine {
    public struct Change: Equatable { public var hidden: Set<String> = [], shown: Set<String> = [] }
    private let store: ListStore, journal: Journal, protected: Set<String>, log: (String) -> Void
    private let lock = NSLock()

    public init(store: ListStore, journal: Journal, protected: Set<String> = [], log: @escaping (String) -> Void = { _ in }) {
        self.store = store; self.journal = journal; self.protected = protected; self.log = log
    }

    public func list() throws -> MenuBarList { try MenuBarList(data: store.read()) }
    public func owned() throws -> Set<String> { try journal.load() }

    /// 让收起的集合恰好等于 ids。
    @discardableResult public func apply(hidden ids: Set<String>) throws -> Change {
        lock.lock(); defer { lock.unlock() }
        return try run(want: ids.subtracting(protected), owned: journal.load())
    }

    /// 只改一个应用，其余应用的开关和记录都不动。
    @discardableResult public func set(_ id: String, hidden: Bool) throws -> Change {
        lock.lock(); defer { lock.unlock() }
        guard !protected.contains(id) else { return Change() }
        return try run(want: hidden ? [id] : [], owned: journal.load(), only: id)
    }

    /// 全部恢复。恢复记录损坏时，用 fallback（勾选列表）兜底。
    @discardableResult public func restoreAll(fallback: Set<String> = []) throws -> Change {
        lock.lock(); defer { lock.unlock() }
        do { return try run(want: [], owned: journal.load()) }
        catch EllideError.journalUnreadable {
            log("recovery record corrupt, restoring \(fallback.count) selected apps instead")
            let c = try run(want: [], owned: fallback, persist: false)
            try journal.setAsideCorrupt()
            return c
        }
    }

    private func run(want: Set<String>, owned: Set<String>, persist: Bool = true, only: String? = nil) throws -> Change {
        var total = Change(), mine = owned
        for attempt in 0...3 {
            let list = try MenuBarList(data: store.read()), state = list.states
            let hide = want.filter { state[$0] == true }
            let show = mine.subtracting(want).filter { (only == nil || only == $0) && state[$0] == false }
            if hide.isEmpty && show.isEmpty {
                // 只继续负责仍被我们关着的条目；已卸载的、被用户手动打开的不再负责。
                let keep = mine.filter { id in (only != nil && only != id) || (want.contains(id) && state[id] == false) }
                if persist, keep != owned || mine != owned || (keep.isEmpty && journal.exists) { try journal.save(keep) }
                if total != Change() { log("switched off \(total.hidden.count), on \(total.shown.count), now hidden \(keep.count)") }
                return total
            }
            guard attempt < 3 else { throw EllideError.verifyFailed(Array(hide.union(show))) }
            mine.formUnion(hide)
            if persist { try journal.save(mine) }
            var changes: [String: Bool] = [:]
            hide.forEach { changes[$0] = false }; show.forEach { changes[$0] = true }
            try store.write(list.setting(changes))
            total.hidden.formUnion(hide); total.shown.formUnion(show)
        }
        return total
    }
}
