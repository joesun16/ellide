import Foundation

/// 恢复记录：哪些应用是由留白关掉的。先写记录再改系统开关，所以任何时刻被杀掉都能复原。
public final class Journal {
    private struct Body: Codable { var version = 1; var owned: [String]; var updated: Date }
    public let url: URL
    public init(url: URL) { self.url = url }

    public var exists: Bool { FileManager.default.fileExists(atPath: url.path) }

    public func load() throws -> Set<String> {
        guard exists else { return [] }
        guard let d = try? Data(contentsOf: url), let b = try? JSONDecoder().decode(Body.self, from: d), b.version == 1 else { throw EllideError.journalUnreadable }
        return Set(b.owned)
    }
    public func save(_ owned: Set<String>) throws {
        if owned.isEmpty { if exists { try FileManager.default.removeItem(at: url) }; return }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let tmp = url.appendingPathExtension("tmp")
        try JSONEncoder().encode(Body(owned: owned.sorted(), updated: Date())).write(to: tmp)
        let h = try FileHandle(forWritingTo: tmp); try h.synchronize(); try h.close()  // 落盘后再替换，断电也不留半个文件
        guard rename(tmp.path, url.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
    }
    /// 记录损坏时移到一旁，保留以便排查。
    public func setAsideCorrupt() throws {
        let to = url.appendingPathExtension("corrupt-\(Int(Date().timeIntervalSince1970))")
        try FileManager.default.moveItem(at: url, to: to)
    }
}
