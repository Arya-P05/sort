import SwiftUI
import UIKit
import Photos
import PhotoSortCore

struct LibraryGridView: View {
    @Bindable var model: LibraryViewModel

    private let columns = [
        GridItem(.flexible(), spacing: 1),
        GridItem(.flexible(), spacing: 1),
        GridItem(.flexible(), spacing: 1)
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 1) {
                ForEach(model.filtered) { record in
                    GridCell(model: model, record: record)
                }
            }
        }
        .background(Color.black)
        .onAppear {
            cacheVisible()
        }
        .onChange(of: model.filtered.map(\.id)) { _, _ in
            cacheVisible()
        }
    }

    private func cacheVisible() {
        let assets = model.filtered.prefix(80).compactMap { model.assets[$0.id] }
        ThumbnailStore.shared.startCaching(assets: Array(assets), side: 140)
    }
}

struct GridCell: View {
    @Bindable var model: LibraryViewModel
    let record: MediaRecord
    @State private var image: UIImage?
    @State private var requestID: PHImageRequestID = PHInvalidImageRequestID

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
                if record.mediaKind == .video {
                    Image(systemName: "play.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(5)
                }
                if model.selecting {
                    Image(systemName: model.selectedIDs.contains(record.id) ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
                if model.staging.contains(record.id) {
                    Color.black.opacity(0.45)
                    Image(systemName: "trash")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.danger)
                        .padding(6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }
            .frame(width: geo.size.width, height: geo.size.width)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture {
                if model.selecting {
                    model.toggleSelection(record.id)
                } else {
                    model.viewerID = record.id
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
