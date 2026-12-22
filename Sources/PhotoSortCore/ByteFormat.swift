import Foundation

public enum ByteFormat {
    public static func compact(_ bytes: Int64) -> String {
        let value = Double(max(0, bytes))
        let kb = 1024.0
        let mb = kb * 1024.0
        let gb = mb * 1024.0
        if value >= gb {
            let amount = value / gb
            return amount >= 10 ? String(format: "%.0f GB", amount) : String(format: "%.1f GB", amount)
        }
        if value >= mb {
            let amount = value / mb
            return amount >= 10 ? String(format: "%.0f MB", amount) : String(format: "%.1f MB", amount)
        }
        if value >= kb {
            return String(format: "%.0f KB", value / kb)
        }
        return "\(Int(value)) B"
    }
}

public enum DurationFormat {
    public static func pill(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let minutes = total / 60
        let remain = total % 60
        return String(format: "%d:%02d", minutes, remain)
    }
}

public enum LibrarySort {
    public static func apply(_ records: [MediaRecord], newestFirst: Bool) -> [MediaRecord] {
        records.sorted { lhs, rhs in
            let left = lhs.createdAt ?? .distantPast
            let right = rhs.createdAt ?? .distantPast
            if left == right { return lhs.id < rhs.id }
            return newestFirst ? left > right : left < right
        }
    }
}

public enum PlaceLabel {
    public static func compact(_ city: String) -> String {
        switch city.lowercased() {
        case "san francisco": return "SF"
        case "new york", "new york city": return "NYC"
        case "los angeles": return "LA"
        default: return city
        }
    }
}
