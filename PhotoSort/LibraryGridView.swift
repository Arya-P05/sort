import SwiftUI
import UIKit
import Photos
import PhotoSortCore

struct LibraryGridView: View {
    @Bindable var model: LibraryViewModel

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 2), count: model.gridColumns)
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(model.filtered) { record in
                    GridCell(model: model, record: record)
                }
            }
            .padding(.bottom, 120)
        }
        .background(Color.black)
        .onAppear { cacheVisible() }
        .onChange(of: model.filtered.map(\.id)) { _, _ in
            cacheVisible()
        }
    }

    private func cacheVisible() {
        let assets = model.filtered.prefix(90).compactMap { model.assets[$0.id] }
        ThumbnailStore.shared.startCaching(assets: Array(assets), side: 140)
    }
}

struct GridCell: View {
    @Bindable var model: LibraryViewModel
    let record: MediaRecord
    @State private var image: UIImage?
    @State private var requestID: PHImageRequestID = PHInvalidImageRequestID

    private var selected: Bool { model.selectedIDs.contains(record.id) }
    private var staged: Bool { model.staging.contains(record.id) }
    private var decisionBadge: GridDecisionBadge {
        GridDecision.badge(
            id: record.id,
            keptIDs: model.triage.keptIDs,
            stagedIDs: model.staging.ids
        )
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottomTrailing) {
                Color.white.opacity(0.04)
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.width)
                        .clipped()
                }
                if staged {
                    Color.black.opacity(0.48)
                }
                if record.mediaKind == .video {
                    Text(DurationFormat.pill(record.duration))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .padding(5)
                }
                if decisionBadge != .none {
                    decisionMark
                        .padding(5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
                if record.isFavorite && !model.selecting {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .padding(6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
                if model.selecting {
                    badge
                        .padding(6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
            }
            .frame(width: geo.size.width, height: geo.size.width)
            .clipped()
            .overlay {
                if selected {
                    Rectangle()
                        .stroke(Color.white, lineWidth: 2)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if model.selecting {
                    model.toggleSelection(record.id)
                } else {
                    model.enterTriage(startingAt: record.id)
                }
            }
            .onLongPressGesture {
                if !model.selecting {
                    model.selecting = true
                }
                model.toggleSelection(record.id)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear { load(side: 140) }
        .onDisappear {
            ThumbnailStore.shared.cancel(requestID)
        }
    }

    @ViewBuilder
    private var decisionMark: some View {
        let deleted = decisionBadge == .deleted
        Image(systemName: deleted ? "xmark" : "checkmark")
            .font(.system(size: 8, weight: .bold))
            .foregroundStyle(deleted ? Color(red: 1.0, green: 0.38, blue: 0.36) : Color(red: 0.30, green: 0.86, blue: 0.46))
            .frame(width: 16, height: 16)
            .background(Color.black.opacity(0.72))
            .clipShape(Circle())
            .overlay {
                Circle().stroke(Color.white.opacity(0.16), lineWidth: 0.5)
            }
    }

    @ViewBuilder
    private var badge: some View {
        if staged {
            Image(systemName: "trash")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Theme.danger)
                .clipShape(Circle())
        } else if selected {
            Image(systemName: "checkmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 20, height: 20)
                .background(Color.white)
                .clipShape(Circle())
        }
    }

    private func load(side: CGFloat) {
        guard let asset = model.assets[record.id] else { return }
        if let cached = ThumbnailStore.shared.cached(id: record.id, side: side) {
            image = cached
            return
        }
        requestID = ThumbnailStore.shared.request(asset: asset, side: side) { loaded in
            image = loaded
        }
    }
}
