import Foundation

public enum FilterEngine {
    public static func matches(
        record: MediaRecord,
        analysis: AnalysisSnapshot?,
        criteria: FilterCriteria
    ) -> Bool {
        if !criteria.kinds.isEmpty && !criteria.kinds.contains(record.mediaKind) {
            return false
        }
        if !criteria.orientations.isEmpty && !criteria.orientations.contains(record.orientation) {
            return false
        }
        if !criteria.dateRange.contains(record.createdAt) {
            return false
        }
        if criteria.requireLocation && !record.hasLocation {
            return false
        }
        if !criteria.cities.isEmpty {
            guard let city = analysis?.city, criteria.cities.contains(city) else {
                return false
            }
        }
        if !criteria.colors.isEmpty {
            guard let color = analysis?.color, criteria.colors.contains(color) else {
                return false
            }
        }
        if !criteria.faceClusterIDs.isEmpty {
            let faces = Set(analysis?.faceClusterIDs ?? [])
            if faces.isDisjoint(with: criteria.faceClusterIDs) {
                return false
            }
        }
        if !criteria.vibes.isEmpty {
            let vibes = analysis?.vibeSet ?? []
            if vibes.isDisjoint(with: criteria.vibes) {
                return false
            }
        }
        return true
    }

    public static func apply(
        records: [MediaRecord],
        analysis: [String: AnalysisSnapshot],
        criteria: FilterCriteria
    ) -> [MediaRecord] {
        records.filter { record in
            matches(record: record, analysis: analysis[record.id], criteria: criteria)
        }
    }

    public static func places(from analysis: [String: AnalysisSnapshot]) -> [PlaceSummary] {
        var counts: [String: (region: String?, count: Int)] = [:]
        for snapshot in analysis.values {
            guard let city = snapshot.city, !city.isEmpty else { continue }
            let current = counts[city] ?? (snapshot.region, 0)
            counts[city] = (current.region ?? snapshot.region, current.count + 1)
        }
        return counts.map { PlaceSummary(city: $0.key, region: $0.value.region, count: $0.value.count) }
            .sorted { lhs, rhs in
                if lhs.count == rhs.count { return lhs.city < rhs.city }
                return lhs.count > rhs.count
            }
    }
}
