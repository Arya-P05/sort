import AVFoundation
import Photos
import SwiftUI
import UIKit
import PhotoSortCore

struct MediaViewer: View {
    @Bindable var model: LibraryViewModel
    let startID: String
    @Environment(\.dismiss) private var dismiss
    @State private var currentID: String = ""
    @State private var drag: CGFloat = 0
    @State private var isScrubbing = false

    private var items: [MediaRecord] { model.filtered }

    private var currentIndex: Int {
        items.firstIndex(where: { $0.id == currentID }) ?? 0
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let record = items.first(where: { $0.id == currentID }) ?? items.first {
                MediaPage(model: model, record: record, onScrubbingChanged: { isScrubbing = $0 })
                    .id(record.id)
                    .offset(x: drag)
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                guard !isScrubbing else { return }
                                drag = value.translation.width
                            }
                            .onEnded { value in
                                guard !isScrubbing else {
                                    drag = 0
                                    return
                                }
                                let threshold: CGFloat = 80
                                if value.translation.width < -threshold {
                                    step(1)
                                } else if value.translation.width > threshold {
                                    step(-1)
                                }
                                withAnimation(.easeOut(duration: 0.18)) { drag = 0 }
                            }
                    )
            }

            VStack {
                HStack {
                    CircleIconButton(systemName: "xmark") { dismiss() }
                    Spacer()
                    if let record = items.first(where: { $0.id == currentID }) {
                        CircleIconButton(systemName: record.isFavorite ? "heart.fill" : "heart") {
                            model.toggleFavorite(id: record.id)
                        }
                        CircleIconButton(systemName: "folder") {
                            model.beginGroup(ids: [record.id])
                        }
                        CircleIconButton(
                            systemName: model.staging.contains(record.id) ? "trash.fill" : "trash",
                            tint: Theme.danger
                        ) {
                            model.staging.toggle(record.id)
                            model.refreshStagedBytes()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                Spacer()
            }
        }
        .onAppear {
            currentID = startID
        }
        .statusBarHidden(true)
    }

    private func step(_ delta: Int) {
        let next = currentIndex + delta
        guard items.indices.contains(next) else { return }
        currentID = items[next].id
    }
}

struct MediaPage: View {
    @Bindable var model: LibraryViewModel
    let record: MediaRecord
    @State private var image: UIImage?
    @State private var player: AVPlayer?
    @State private var scale: CGFloat = 1
    var onScrubbingChanged: (Bool) -> Void = { _ in }

    var body: some View {
        ZStack {
            Color.black
            if record.mediaKind == .video {
                if let player {
                    AspectFitPlayerView(player: player)
                        .ignoresSafeArea()
                        .onAppear { player.play() }
                        .onDisappear { player.pause() }
                    VStack {
                        Spacer()
                        VideoScrubberBar(
                            player: player,
                            fallbackDuration: record.duration,
                            onScrubbingChanged: onScrubbingChanged
                        )
                        .id(ObjectIdentifier(player))
                        .padding(.horizontal, 18)
                        .padding(.bottom, 28)
                    }
                } else {
                    ProgressView().tint(.white)
                }
            } else if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { scale = max(1, $0) }
                            .onEnded { _ in
                                withAnimation(.easeOut(duration: 0.15)) { scale = 1 }
                            }
                    )
            } else {
                ProgressView().tint(.white)
            }
        }
        .task(id: record.id) {
            await load()
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }

    private func load() async {
        guard let asset = model.assets[record.id] else { return }
        if record.mediaKind == .video {
            player = await requestPlayer(asset)
        } else {
            ThumbnailStore.shared.requestFull(asset: asset) { loaded in
                image = loaded
            }
        }
    }

    private func requestPlayer(_ asset: PHAsset) async -> AVPlayer? {
        await withCheckedContinuation { continuation in
            let options = PHVideoRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .automatic
            PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { item, _ in
                if let item {
                    continuation.resume(returning: AVPlayer(playerItem: item))
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}
