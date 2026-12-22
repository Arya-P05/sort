import Foundation

public struct HistogramBucket: Equatable, Sendable, Hashable {
    public var start: Date
    public var end: Date
    public var count: Int

    public init(start: Date, end: Date, count: Int) {
        self.start = start
        self.end = end
        self.count = count
    }
}

public enum DateHistogram {
    public static func monthBuckets(
        dates: [Date],
        calendar: Calendar = Calendar.current
    ) -> [HistogramBucket] {
        let valid = dates.sorted()
        guard let first = valid.first, let last = valid.last else { return [] }
        guard let startMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: first)),
              let endMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: last)) else {
            return []
        }

        var buckets: [HistogramBucket] = []
        var cursor = startMonth
        while cursor <= endMonth {
            let next = calendar.date(byAdding: .month, value: 1, to: cursor) ?? cursor
            let count = valid.filter { $0 >= cursor && $0 < next }.count
            buckets.append(HistogramBucket(start: cursor, end: next.addingTimeInterval(-1), count: count))
            cursor = next
        }
        return buckets
    }

    public static func range(
        buckets: [HistogramBucket],
        startIndex: Int,
        endIndex: Int
    ) -> DateRange {
        guard !buckets.isEmpty else { return DateRange() }
        let lower = max(0, min(startIndex, endIndex, buckets.count - 1))
        let upper = min(buckets.count - 1, max(startIndex, endIndex, 0))
        if lower == 0 && upper == buckets.count - 1 {
            return DateRange()
        }
        return DateRange(start: buckets[lower].start, end: buckets[upper].end)
    }

    public static func monthLabel(_ date: Date, calendar: Calendar = Calendar.current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM yyyy"
        return formatter.string(from: date)
    }
}
