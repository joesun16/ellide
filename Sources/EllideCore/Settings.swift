import Foundation

public struct Settings: Codable, Equatable {
    /// 勾选要收起的应用。
    public var hidden: Set<String> = []
    /// 总开关。关闭时所有图标都在菜单栏里。
    public var collapsed = true
    public init() {}
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        hidden = try c.decodeIfPresent(Set<String>.self, forKey: .hidden) ?? []
        collapsed = try c.decodeIfPresent(Bool.self, forKey: .collapsed) ?? true
    }

    public static func load(_ url: URL) -> Settings {
        for u in [url, url.appendingPathExtension("bak")] {
            if let d = try? Data(contentsOf: u), let s = try? JSONDecoder().decode(Settings.self, from: d) { return s }
        }
        return Settings()
    }
    /// 保存前把上一份有效的配置留作 .bak。
    public func save(_ url: URL) throws {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let old = try? Data(contentsOf: url), (try? JSONDecoder().decode(Settings.self, from: old)) != nil { try? old.write(to: url.appendingPathExtension("bak"), options: .atomic) }
        try e.encode(self).write(to: url, options: .atomic)
    }
}

public enum Paths {
    public static let appID = "com.ellapuede.ellide"
    /// 调试构建会改到临时目录，不碰真实记录。
    nonisolated(unsafe) public static var support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Ellide")
    public static var journal: URL { support.appendingPathComponent("recovery.json") }
    public static var settings: URL { support.appendingPathComponent("config.json") }
    public static var log: URL { support.appendingPathComponent("ellide.log") }
}

/// 界面文字：代码里写中文，英文在 Resources/en.lproj。
public func L(_ v: String.LocalizationValue) -> String { String(localized: v) }

/// 日志只记应用标识和操作结果，不记菜单内容。超过 256 KB 时轮换一份。
public func appendLog(_ s: String) {
    let u = Paths.log, fm = FileManager.default
    try? fm.createDirectory(at: Paths.support, withIntermediateDirectories: true)
    if let n = (try? fm.attributesOfItem(atPath: u.path))?[.size] as? Int, n > 256_000 {
        let old = u.appendingPathExtension("1"); try? fm.removeItem(at: old); try? fm.moveItem(at: u, to: old)
    }
    if !fm.fileExists(atPath: u.path) { fm.createFile(atPath: u.path, contents: nil) }
    guard let h = try? FileHandle(forWritingTo: u) else { return }
    defer { try? h.close() }
    _ = try? h.seekToEnd(); try? h.write(contentsOf: Data("\(Date().formatted(.iso8601)) [\(getpid())] \(s)\n".utf8))
}
