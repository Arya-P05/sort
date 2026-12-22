import Foundation

public enum DatePreset: String, Codable, Sendable, Hashable, CaseIterable {
    case day
    case week
    case month
    case year
    case all
}

public struct DateRange: Equatable, Sendable, Hashable, Codable {
    public var start: Date?
    public var end: Date?

    public init(start: Date? = nil, end: Date? = nil) {
        self.start = start
        self.end = end
    }

    public var isUnbounded: Bool {
        start == nil && end == nil
    }

    public func contains(_ date: Date?) -> Bool {
        guard let date else { return isUnbounded }
        if let start, date < start { return false }
        if let end, date > end { return false }
        return true
    }

    public static func preset(
        _ preset: DatePreset,
        now: Date = Date(),
        calendar: Calendar = Calendar.current
    ) -> DateRange {
        switch preset {
        case .all:
            return DateRange()
        case .day:
            let start = calendar.startOfDay(for: now)
            return DateRange(start: start, end: now)
        case .week:
            let start = calendar.date(byAdding: .day, value: -7, to: now) ?? now
            return DateRange(start: start, end: now)
        case .month:
            let start = calendar.date(byAdding: .day, value: -30, to: now) ?? now
            return DateRange(start: start, end: now)
        case .year:
            let start = calendar.date(from: calendar.dateComponents([.year], from: now)) ?? now
            return DateRange(start: start, end: now)
        }
    }
}
