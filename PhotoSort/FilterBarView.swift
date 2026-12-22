import CoreLocation
import MapKit
import SwiftUI
import UIKit
import PhotoSortCore

struct FilterSheetView: View {
    @Bindable var model: LibraryViewModel
    @State private var startIndex = 0
    @State private var endIndex = 0

    private var buckets: [HistogramBucket] { model.histogramBuckets }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture {
                    model.showFilterSheet = false
                }

            ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                Capsule()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: 36, height: 5)
                    .padding(.top, 8)

                HStack {
                    FormatFilterToggle(
                        photoActive: model.draftCriteria.kinds.contains(.photo),
                        videoActive: model.draftCriteria.kinds.contains(.video),
                        screenshotsActive: model.draftCriteria.screenshotsOnly,
                        onPhoto: { toggleDraftKind(.photo) },
                        onVideo: { toggleDraftKind(.video) },
                        onScreenshots: { model.draftCriteria.toggleScreenshotsOnly() }
                    )
                    Spacer()
                    SegmentToggle(
                        leftIcon: "rectangle.portrait",
                        rightIcon: "rectangle",
                        leftActive: model.draftCriteria.orientations.contains(.portrait),
                        rightActive: model.draftCriteria.orientations.contains(.landscape),
                        onLeft: { toggleDraftOrientation(.portrait) },
                        onRight: { toggleDraftOrientation(.landscape) }
                    )
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Theme.filterSwatches, id: \.self) { bucket in
                            Button {
                                model.draftCriteria.toggleColor(bucket)
                            } label: {
                                Circle()
                                    .fill(Theme.color(for: bucket))
                                    .frame(width: 28, height: 28)
                                    .overlay {
                                        Circle()
                                            .stroke(
                                                model.draftCriteria.colors.contains(bucket) ? Color.white : Color.clear,
                                                lineWidth: 2
                                            )
                                            .padding(-3)
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 2)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(visibleFaces) { cluster in
                            Button {
                                model.draftCriteria.toggleFace(cluster.id)
                            } label: {
                                FaceChip(
                                    image: model.faceCrops[cluster.id],
                                    active: model.draftCriteria.faceClusterIDs.contains(cluster.id)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        Button {
                            if model.auth == .limited {
                                PhotoLibraryService.presentLimitedLibraryPicker()
                            } else {
                                model.showAllFaces.toggle()
                                Task { await model.loadFaceCrops(model.faceClusters) }
                            }
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Color.white.opacity(0.08))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                DateHistogramSlider(
                    buckets: buckets,
                    startIndex: $startIndex,
                    endIndex: $endIndex
                ) {
                    model.draftCriteria.dateRange = DateHistogram.range(
                        buckets: buckets,
                        startIndex: startIndex,
                        endIndex: endIndex
                    )
                }

                PlaceMapCard(
                    places: model.places,
                    records: model.records,
                    analysis: model.analysis,
                    criteria: model.draftCriteria
                ) { cluster in
                    model.draftCriteria.togglePlace(cluster)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Vibe.allCases, id: \.self) { vibe in
                            let active = model.draftCriteria.vibes.contains(vibe)
                            Button {
                                model.draftCriteria.toggleVibe(vibe)
                            } label: {
                                Text(vibe.title)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(active ? Color.black : Color.white.opacity(0.82))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(active ? Color.white : Color.white.opacity(0.06))
                                    .clipShape(Capsule())
                                    .overlay {
                                        Capsule().stroke(active ? Color.clear : Theme.hairline, lineWidth: 1)
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack {
                    CircleIconButton(systemName: "xmark") {
                        model.clearAndCloseFilters()
                    }
                    Spacer()
                    Button {
                        model.applyDraftFilters()
                    } label: {
                        HStack(spacing: 6) {
                            Text("\(model.draftMatchCount)")
                                .font(.system(size: 15, weight: .semibold))
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .foregroundStyle(.black)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.white)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 8)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 10)
            }
            .background(Color(white: 0.07))
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.horizontal, 0)
        }
        .ignoresSafeArea(edges: .bottom)
        .onAppear {
            syncSliderFromDraft()
        }
    }

    private var visibleFaces: [FaceClusterSummary] {
        model.showAllFaces ? model.faceClusters : Array(model.faceClusters.prefix(8))
    }

    private func toggleDraftKind(_ kind: MediaKind) {
        if model.draftCriteria.kinds == [kind] {
            model.draftCriteria.kinds = []
        } else {
            model.draftCriteria.kinds = [kind]
        }
    }

    private func toggleDraftOrientation(_ orientation: MediaOrientation) {
        if model.draftCriteria.orientations == [orientation] {
            model.draftCriteria.orientations = []
        } else {
            model.draftCriteria.orientations = [orientation]
        }
    }

    private func syncSliderFromDraft() {
        guard !buckets.isEmpty else {
            startIndex = 0
            endIndex = 0
            return
        }
        if model.draftCriteria.dateRange.isUnbounded {
            startIndex = 0
            endIndex = buckets.count - 1
            return
        }
        startIndex = buckets.firstIndex { bucket in
            guard let start = model.draftCriteria.dateRange.start else { return true }
            return bucket.end >= start
        } ?? 0
        endIndex = buckets.lastIndex { bucket in
            guard let end = model.draftCriteria.dateRange.end else { return true }
            return bucket.start <= end
        } ?? (buckets.count - 1)
    }
}

struct FaceChip: View {
    let image: UIImage?
    let active: Bool

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Circle().fill(Color.white.opacity(0.12))
                    .overlay {
                        Image(systemName: "person.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.muted)
                    }
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(Circle())
        .overlay {
            Circle()
                .stroke(active ? Color.white : Color.clear, lineWidth: 2)
                .padding(-3)
        }
    }
}

struct DateHistogramSlider: View {
    let buckets: [HistogramBucket]
    @Binding var startIndex: Int
    @Binding var endIndex: Int
    let onChange: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let maxCount = max(buckets.map(\.count).max() ?? 1, 1)
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(Array(buckets.enumerated()), id: \.offset) { index, bucket in
                        let inRange = index >= min(startIndex, endIndex) && index <= max(startIndex, endIndex)
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(inRange ? Color.white : Color.white.opacity(0.18))
                            .frame(height: max(4, geo.size.height * CGFloat(bucket.count) / CGFloat(maxCount)))
                    }
                }
            }
            .frame(height: 54)

            GeometryReader { geo in
                let count = max(buckets.count - 1, 1)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.16))
                        .frame(height: 3)
                    Capsule()
                        .fill(Color.white)
                        .frame(
                            width: max(0, xPosition(endIndex, width: geo.size.width, count: count) - xPosition(startIndex, width: geo.size.width, count: count)),
                            height: 3
                        )
                        .offset(x: xPosition(min(startIndex, endIndex), width: geo.size.width, count: count))
                    thumb
                        .offset(x: xPosition(startIndex, width: geo.size.width, count: count) - 9)
                        .gesture(drag(forStart: true, width: geo.size.width, count: count))
                    thumb
                        .offset(x: xPosition(endIndex, width: geo.size.width, count: count) - 9)
                        .gesture(drag(forStart: false, width: geo.size.width, count: count))
                }
                .coordinateSpace(name: "dateTrack")
            }
            .frame(height: 22)

            HStack {
                Text(label(for: min(startIndex, endIndex)))
                Spacer()
                Text(label(for: max(startIndex, endIndex)))
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Theme.muted)
        }
    }

    private var thumb: some View {
        Circle()
            .fill(Color.white)
            .frame(width: 18, height: 18)
    }

    private func label(for index: Int) -> String {
        guard buckets.indices.contains(index) else { return "" }
        return DateHistogram.monthLabel(buckets[index].start)
    }

    private func xPosition(_ index: Int, width: CGFloat, count: Int) -> CGFloat {
        CGFloat(index) / CGFloat(count) * width
    }

    private func drag(forStart: Bool, width: CGFloat, count: Int) -> some Gesture {
        DragGesture(coordinateSpace: .named("dateTrack"))
            .onChanged { value in
                guard !buckets.isEmpty else { return }
                let ratio = min(1, max(0, value.location.x / max(width, 1)))
                let index = Int((ratio * CGFloat(count)).rounded())
                if forStart {
                    startIndex = min(index, endIndex)
                } else {
                    endIndex = max(index, startIndex)
                }
                onChange()
            }
    }
}

struct FormatFilterToggle: View {
    var photoActive: Bool
    var videoActive: Bool
    var screenshotsActive: Bool
    let onPhoto: () -> Void
    let onVideo: () -> Void
    let onScreenshots: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            segment(icon: "photo", active: photoActive, action: onPhoto)
            segment(icon: "play.fill", active: videoActive, action: onVideo)
            segment(icon: "iphone", active: screenshotsActive, action: onScreenshots)
        }
        .padding(4)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        }
    }

    private func segment(icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(active ? Color.black : Color.white.opacity(0.7))
                .frame(width: 44, height: 36)
                .background(active ? Color.white : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct PlaceMapCard: View {
    let places: [PlaceSummary]
    let records: [MediaRecord]
    let analysis: [String: AnalysisSnapshot]
    let criteria: FilterCriteria
    let onToggle: (LocationCluster) -> Void

    @State private var camera: MapCameraPosition = .automatic

    private var clusters: [LocationCluster] {
        FilterEngine.locationClusters(records: records, analysis: analysis)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Map(position: $camera, interactionModes: [.pan, .zoom]) {
                ForEach(clusters) { cluster in
                    Annotation("", coordinate: CLLocationCoordinate2D(latitude: cluster.latitude, longitude: cluster.longitude)) {
                        Button {
                            onToggle(cluster)
                        } label: {
                            Circle()
                                .fill(criteria.isPlaceSelected(cluster) ? Color.white : Color.white.opacity(0.78))
                                .frame(
                                    width: criteria.isPlaceSelected(cluster) ? 14 : 9,
                                    height: criteria.isPlaceSelected(cluster) ? 14 : 9
                                )
                                .overlay {
                                    Circle().stroke(Color.black.opacity(0.35), lineWidth: 1)
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .mapStyle(.standard(emphasis: .muted))
            .environment(\.colorScheme, .dark)
            .frame(height: 156)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            }
            .onAppear { fitCamera(animated: false) }
            .onChange(of: criteria.cities) { _, _ in
                fitCamera(animated: true)
            }
            .onChange(of: criteria.locationKeys) { _, _ in
                fitCamera(animated: true)
            }

            if !places.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(places) { place in
                            let cluster = clusters.first(where: { $0.city == place.city })
                                ?? LocationCluster(
                                    id: "city:\(place.city)",
                                    city: place.city,
                                    latitude: 0,
                                    longitude: 0,
                                    count: place.count,
                                    assetIDs: []
                                )
                            let active = criteria.cities.contains(place.city)
                            Button {
                                onToggle(cluster)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "mappin")
                                        .font(.system(size: 10, weight: .semibold))
                                    Text(PlaceLabel.compact(place.city))
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .foregroundStyle(active ? Color.black : Color.white.opacity(0.85))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(active ? Color.white : Color.white.opacity(0.06))
                                .clipShape(Capsule())
                                .overlay {
                                    Capsule().stroke(active ? Color.clear : Theme.hairline, lineWidth: 1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func fitCamera(animated: Bool) {
        let selected = clusters.filter { criteria.isPlaceSelected($0) }
        let targets = selected.isEmpty ? clusters : selected
        let coordinates = targets.map {
            CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
        }
        let next = MapCameraPosition.region(Self.region(fitting: coordinates))
        if animated {
            withAnimation(.easeInOut(duration: 0.35)) {
                camera = next
            }
        } else {
            camera = next
        }
    }

    private static func region(fitting coordinates: [CLLocationCoordinate2D]) -> MKCoordinateRegion {
        guard let first = coordinates.first else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 20, longitude: 0),
                span: MKCoordinateSpan(latitudeDelta: 80, longitudeDelta: 80)
            )
        }
        var minLat = first.latitude
        var maxLat = first.latitude
        var minLon = first.longitude
        var maxLon = first.longitude
        for coordinate in coordinates {
            minLat = min(minLat, coordinate.latitude)
            maxLat = max(maxLat, coordinate.latitude)
            minLon = min(minLon, coordinate.longitude)
            maxLon = max(maxLon, coordinate.longitude)
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: (minLat + maxLat) / 2,
                longitude: (minLon + maxLon) / 2
            ),
            span: MKCoordinateSpan(
                latitudeDelta: max((maxLat - minLat) * 1.45, 0.05),
                longitudeDelta: max((maxLon - minLon) * 1.45, 0.05)
            )
        )
    }
}
