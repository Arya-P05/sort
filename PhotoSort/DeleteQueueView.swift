import SwiftUI
import UIKit
import PhotoSortCore

struct DeleteQueueView: View {
    @Bindable var model: LibraryViewModel

    private let columns = [
        GridItem(.flexible(), spacing: 1),
        GridItem(.flexible(), spacing: 1),
        GridItem(.flexible(), spacing: 1)
    ]

    var body: some View {
        VStack(spacing: 0) {
            if model.staging.isEmpty {
                Spacer()
                Image(systemName: "trash")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(Theme.muted)
                Spacer()
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 1) {
                        ForEach(model.staging.ids, id: \.self) { id in
                            if let record = model.records.first(where: { $0.id == id }) {
                                QueueCell(model: model, record: record)
                            }
                        }
                    }
                }
                Button {
                    model.confirmDelete = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "trash")
                        Text("\(model.staging.count)")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Theme.danger)
                }
                .buttonStyle(.plain)
            }
        }
        .background(Color.black)
    }
}

struct QueueCell: View {
    @Bindable var model: LibraryViewModel
    let record: MediaRecord
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topTrailing) {
                Color.white.opacity(0.04)
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.width)
                        .clipped()
                }
                Button {
                    model.unstage(record.id)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.white)
                        .padding(6)
                }
                .buttonStyle(.plain)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear {
            guard let asset = model.assets[record.id] else { return }
            ThumbnailStore.shared.request(asset: asset, side: 140) { image = $0 }
        }
    }
}
