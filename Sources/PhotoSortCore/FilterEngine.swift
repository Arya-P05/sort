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
        if criteria.screenshotsOnly && !record.isScreenshot {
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
        if !criteria.cities.isEmpty || !criteria.locationKeys.isEmpty {
            let cityMatch = analysis?.city.map { criteria.cities.contains($0) } ?? false
            let keyMatch: Bool = {
                guard let latitude = record.latitude, let longitude = record.longitude else { return false }
                return criteria.locationKeys.contains(GeoRounding.cacheKey(latitude: latitude, longitude: longitude))
            }()
            if !cityMatch && !keyMatch {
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

    public static func locationClusters(
        records: [MediaRecord],
        analysis: [String: AnalysisSnapshot]
    ) -> [LocationCluster] {
        var grouped: [String: (city: String?, lats: [Double], lons: [Double], ids: [String])] = [:]
        for record in records {
            guard let latitude = record.latitude, let longitude = record.longitude else { continue }
            let city = analysis[record.id]?.city?.trimmingCharacters(in: .whitespacesAndNewlines)
            let key: String
            if let city, !city.isEmpty {
                key = "city:\(city)"
            } else {
                key = GeoRounding.cacheKey(latitude: latitude, longitude: longitude)
            }
            var bucket = grouped[key] ?? (city?.isEmpty == false ? city : nil, [], [], [])
            bucket.lats.append(latitude)
            bucket.lons.append(longitude)
            bucket.ids.append(record.id)
            grouped[key] = bucket
        }
        return grouped.map { key, bucket in
            let count = Double(max(bucket.ids.count, 1))
            return LocationCluster(
                id: key,
                city: bucket.city,
                latitude: bucket.lats.reduce(0, +) / count,
                longitude: bucket.lons.reduce(0, +) / count,
                count: bucket.ids.count,
                assetIDs: bucket.ids
            )
        }
        .sorted { lhs, rhs in
            if lhs.count == rhs.count { return lhs.id < rhs.id }
            return lhs.count > rhs.count
        }
    }
}
