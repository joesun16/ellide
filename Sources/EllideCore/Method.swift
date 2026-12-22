import Foundation

/// 收起图标的办法，由系统版本决定。
public enum Method: String, Sendable {
    case switches  // macOS 26 起：系统设置里的「允许在菜单栏中显示」，按应用勾选
    case spacer    // macOS 15：按位置，三个点左边的都收起

    public static func suited(to major: Int) -> Method { major >= 26 ? .switches : .spacer }
    public static let system = suited(to: ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
}
