import Foundation

/// 系统「允许在菜单栏中显示」列表里的一个应用。
public struct ListedApp: Equatable, Identifiable, Sendable {
    public let id: String  // bundle identifier
    public let allowed: Bool
    /// 替它显示图标的辅助程序；图标入口可能在这些进程里，而不在主应用里。
    public let helpers: [String]
    public init(id: String, allowed: Bool, helpers: [String] = []) { self.id = id; self.allowed = allowed; self.helpers = helpers }
    public var members: [String] { [id] + helpers }
    /// 设置里要不要列出来。系统会一直记着所有放过图标的应用，这里只要此刻会出现在菜单栏的：正在运行，而且没有被用户在系统设置里关掉。
    /// 已经勾选、或者被留白收起的始终保留，否则没法取消。
    public func isListed(running: Set<String>, chosen: Set<String>) -> Bool { chosen.contains(id) || (allowed && !running.isDisjoint(with: members)) }
}

public enum EllideError: LocalizedError, Equatable {
    case noAccess
    case unsupportedFormat(String)
    case verifyFailed([String])
    case journalUnreadable

    public var errorDescription: String? {
        switch self {
        case .noAccess: L("没有菜单栏设置的访问权限，请重新选择文件夹。")
        case .unsupportedFormat(let why): L("系统菜单栏设置的格式和预期不同（\(why)），为安全起见没有做任何修改。")
        case .verifyFailed(let ids): L("有 \(ids.count) 个应用的开关没有改成功：\(ids.sorted().joined(separator: ", "))")
        case .journalUnreadable: L("恢复记录损坏，已停止收起。请关闭「收起图标」，图标会全部恢复。")
        }
    }
}

/// 列表的格式为 [键, 值, 键, 值…]。只改能看懂的条目的 isAllowed，其余内容原样写回。
public struct MenuBarList {
    private let elements: [Any]
    private let indexes: [String: [Int]]  // 同一应用偶尔会登记两次，一起处理
    public let apps: [ListedApp]
    public let unmanaged: Int

    public init(data: Data) throws {
        guard let list = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [Any], list.count.isMultiple(of: 2)
        else { throw EllideError.unsupportedFormat("not a key/value list") }
        var order: [String] = [], indexes: [String: [Int]] = [:], allowed: [String: Bool] = [:], helpers: [String: [String]] = [:], unmanaged = 0
        for k in stride(from: 0, to: list.count, by: 2) {
            guard let id = Self.bundleID(list[k]), let value = list[k + 1] as? [String: Any], let n = value["isAllowed"] as? NSNumber,
                  CFGetTypeID(n) == CFBooleanGetTypeID() else { unmanaged += 1; continue }
            if indexes[id] == nil { order.append(id) }
            indexes[id, default: []].append(k + 1)
            allowed[id] = (allowed[id] ?? false) || n.boolValue
            for h in (value["menuItemLocations"] as? [Any] ?? []).compactMap(Self.bundleID) where h != id && helpers[id]?.contains(h) != true { helpers[id, default: []].append(h) }
        }
        if order.isEmpty && !list.isEmpty { throw EllideError.unsupportedFormat("no recognizable entries") }
        elements = list; self.indexes = indexes; self.unmanaged = unmanaged
        apps = order.map { ListedApp(id: $0, allowed: allowed[$0]!, helpers: helpers[$0] ?? []) }
    }

    private static func bundleID(_ key: Any) -> String? {
        guard let id = ((key as? [String: Any])?["bundle"] as? [String: Any])?["_0"] as? String, !id.isEmpty else { return nil }
        return id
    }

    public var states: [String: Bool] { Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0.allowed) }) }

    public func setting(_ changes: [String: Bool]) throws -> Data {
        var out = elements
        for (id, on) in changes { for i in indexes[id] ?? [] {
            guard var value = out[i] as? [String: Any] else { continue }
            value["isAllowed"] = on; out[i] = value
        } }
        return try PropertyListSerialization.data(fromPropertyList: out, format: .binary, options: 0)
    }
}

public protocol ListStore: AnyObject {
    func read() throws -> Data
    func write(_ data: Data) throws
}

/// 控制中心的设置。读写方式参考 MenuBarHider（MIT，happy666End/MenuBarHider）。
/// 使用未公开的系统函数；函数缺失时报错，不会崩溃。
public final class SystemListStore: ListStore {
    public static let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Group Containers/group.com.apple.controlcenter")

    private typealias Copy = @convention(c) (CFString, CFString, CFString, CFString, CFString) -> Unmanaged<CFPropertyList>?
    private typealias Put = @convention(c) (CFString, CFPropertyList?, CFString, CFString, CFString, CFString) -> Void
    private typealias Sync = @convention(c) (CFString, CFString, CFString, CFString) -> Bool
    private let copy: Copy, put: Put, sync: Sync
    private let app = "group.com.apple.controlcenter" as CFString, key = "trackedApplications" as CFString
    private let user = kCFPreferencesCurrentUser, host = kCFPreferencesAnyHost, container = SystemListStore.folder.path as CFString

    public init() throws {
        guard let h = dlopen("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation", RTLD_NOW),
              let c = dlsym(h, "_CFPreferencesCopyValueWithContainer"), let p = dlsym(h, "_CFPreferencesSetValueWithContainer"),
              let s = dlsym(h, "_CFPreferencesSynchronizeWithContainer")
        else { throw EllideError.unsupportedFormat("system function missing") }
        copy = unsafeBitCast(c, to: Copy.self); put = unsafeBitCast(p, to: Put.self); sync = unsafeBitCast(s, to: Sync.self)
    }
    public func read() throws -> Data {
        guard sync(app, user, host, container), let v = copy(key, app, user, host, container)?.takeRetainedValue() else { throw EllideError.noAccess }
        guard let d = v as? Data else { throw EllideError.unsupportedFormat("unexpected type") }
        return d
    }
    public func write(_ data: Data) throws {
        put(key, data as CFData, app, user, host, container)
        guard sync(app, user, host, container) else { throw EllideError.noAccess }
    }
}

/// 内存版，用于测试和界面演示。
public final class MemoryListStore: ListStore {
    public var data: Data
    public var writes = 0
    public var onWrite: ((Data) throws -> Data)?
    public init(_ data: Data) { self.data = data }
    public convenience init(apps: [(String, Bool)]) {
        let list: [Any] = apps.flatMap { [["bundle": ["_0": $0.0]], ["isAllowed": $0.1]] as [Any] }
        self.init(try! PropertyListSerialization.data(fromPropertyList: list, format: .binary, options: 0))
    }
    public func read() throws -> Data { data }
    public func write(_ d: Data) throws { writes += 1; data = try onWrite?(d) ?? d }
}
