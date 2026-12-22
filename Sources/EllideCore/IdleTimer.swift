import Foundation

/// 展开后多久没人用菜单栏就收起。只管计时，「有没有人用」由外面告诉它。
public struct IdleTimer: Equatable {
    /// 可选的秒数；0 是不自动收起。
    public static let choices = [0, 10, 30, 60, 300, 900]
    public let delay: TimeInterval
    private var last: TimeInterval
    public init(delay: Int, now: TimeInterval) { self.delay = TimeInterval(delay); last = now }
    /// touched：鼠标正在菜单栏上。open：点开的菜单或面板还没关，只在快到时间时才检查。返回 true 表示该收起了。
    public mutating func tick(now: TimeInterval, touched: Bool, open: () -> Bool) -> Bool {
        guard delay > 0 else { return false }
        if touched { last = now; return false }
        guard now - last >= delay else { return false }
        if open() { last = now; return false }
        return true
    }
}
