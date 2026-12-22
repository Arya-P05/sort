import SwiftUI
import UIKit

struct AlbumPickerView: View {
    @Bindable var model: LibraryViewModel
    @State private var newTitle = ""
    @State private var creating = false

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                CircleIconButton(systemName: "plus") {
                    creating.toggle()
                }
                if creating {
                    TextField("", text: $newTitle)
                        .textFieldStyle(.plain)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    CircleIconButton(systemName: "checkmark") {
                        Task { await model.createAlbumAndAdd(title: newTitle) }
                    }
                }
                Spacer()
                CircleIconButton(systemName: "xmark") {
                    model.showAlbumPicker = false
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(model.albums) { album in
                        Button {
                            Task { await model.addPendingToAlbum(album.id) }
                        } label: {
                            HStack(spacing: 12) {
                                AlbumCover(model: model, assetID: album.coverAssetID)
                                Text(album.title)
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(album.count)")
                                    .foregroundStyle(Theme.muted)
                                    .font(.system(size: 13))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .background(Color.black)
        .task {
            await model.refreshAlbums()
        }
    }
}

struct AlbumCover: View {
    @Bindable var model: LibraryViewModel
    let assetID: String?
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.white.opacity(0.08)
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .onAppear {
            guard let assetID, let asset = model.assets[assetID] else { return }
            ThumbnailStore.shared.request(asset: asset, side: 44) { image = $0 }
        }
    }
}
