import SwiftUI
import UIKit
import PhotoSortCore

struct FilterBarView: View {
    @Bindable var model: LibraryViewModel

    var body: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    IconButton(
                        systemName: "photo",
                        active: model.criteria.kinds.contains(.photo)
                    ) {
                        model.criteria.toggleKind(.photo)
                        model.rebuildTriage()
                    }
                    IconButton(
                        systemName: "video",
                        active: model.criteria.kinds.contains(.video)
                    ) {
                        model.criteria.toggleKind(.video)
                        model.rebuildTriage()
                    }
                    IconButton(
                        systemName: "rectangle.portrait",
                        active: model.criteria.orientations.contains(.portrait)
                    ) {
                        model.criteria.toggleOrientation(.portrait)
                        model.rebuildTriage()
                    }
                    IconButton(
                        systemName: "rectangle",
                        active: model.criteria.orientations.contains(.landscape)
                    ) {
                        model.criteria.toggleOrientation(.landscape)
                        model.rebuildTriage()
                    }
                    IconButton(
                        systemName: "calendar",
                        active: !model.criteria.dateRange.isUnbounded
                    ) {
                        model.showDatePicker = true
                    }
                    IconButton(
                        systemName: "mappin",
                        active: model.criteria.requireLocation || !model.criteria.cities.isEmpty
                    ) {
                        model.criteria.requireLocation.toggle()
                        model.rebuildTriage()
                    }
                    IconButton(
                        systemName: "building.2.crop.circle",
                        active: !model.criteria.cities.isEmpty
                    ) {
                        model.showPlaces = true
                    }
                    if !model.criteria.isEmpty {
                        IconButton(systemName: "arrow.counterclockwise") {
                            model.criteria.reset()
                            model.rebuildTriage()
                        }
                    }
                }
                .padding(.horizontal, 12)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ColorBucket.allCases, id: \.self) { bucket in
                        Button {
                            model.criteria.toggleColor(bucket)
                            model.rebuildTriage()
                        } label: {
                            Circle()
                                .fill(Theme.color(for: bucket))
                                .frame(width: 22, height: 22)
                                .overlay {
                                    Circle()
                                        .stroke(
                                            model.criteria.colors.contains(bucket) ? Color.white : Color.white.opacity(0.18),
                                            lineWidth: model.criteria.colors.contains(bucket) ? 2 : 1
                                        )
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
            }

            if !model.faceClusters.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(model.faceClusters.prefix(24)) { cluster in
                            Button {
                                model.criteria.toggleFace(cluster.id)
                                model.rebuildTriage()
                            } label: {
                                FaceChip(
                                    image: model.faceCrops[cluster.id],
                                    active: model.criteria.faceClusterIDs.contains(cluster.id)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Vibe.allCases, id: \.self) { vibe in
                        IconButton(
                            systemName: vibe.symbolName,
                            active: model.criteria.vibes.contains(vibe)
                        ) {
                            model.criteria.toggleVibe(vibe)
                            model.rebuildTriage()
                        }
                    }
                }
                .padding(.horizontal, 12)
            }
        }
        .padding(.vertical, 8)
        .background(Color.black)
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
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.muted)
                    }
            }
        }
        .frame(width: 32, height: 32)
        .clipShape(Circle())
        .overlay {
            Circle().stroke(active ? Color.white : Color.white.opacity(0.15), lineWidth: active ? 2 : 1)
        }
    }
}

struct DateFilterSheet: View {
    @Bindable var model: LibraryViewModel

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 10) {
                presetButton("1d", .day)
                presetButton("7d", .week)
                presetButton("30d", .month)
                presetButton("1y", .year)
                presetButton("∞", .all)
            }
            DatePicker(
                "",
                selection: Binding(
                    get: { model.criteria.dateRange.start ?? Date() },
                    set: { model.criteria.dateRange.start = $0; model.rebuildTriage() }
                ),
                displayedComponents: .date
            )
            .labelsHidden()
            .colorScheme(.dark)
            DatePicker(
                "",
                selection: Binding(
                    get: { model.criteria.dateRange.end ?? Date() },
                    set: { model.criteria.dateRange.end = $0; model.rebuildTriage() }
                ),
                displayedComponents: .date
            )
            .labelsHidden()
            .colorScheme(.dark)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }

    private func presetButton(_ title: String, _ preset: DatePreset) -> some View {
        Button {
            model.criteria.dateRange = DateRange.preset(preset)
            model.rebuildTriage()
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.1))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct PlaceFilterSheet: View {
    @Bindable var model: LibraryViewModel

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(model.places) { place in
                    Button {
                        model.criteria.toggleCity(place.city)
                        model.rebuildTriage()
                    } label: {
                        HStack {
                            Text(place.city)
                                .foregroundStyle(.white)
                            if let region = place.region, !region.isEmpty {
                                Text(region)
                                    .foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            if model.criteria.cities.contains(place.city) {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .background(Color.black)
    }
}
