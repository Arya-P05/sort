import AVKit
import Photos
import SwiftUI
import UIKit
import PhotoSortCore

struct TriageView: View {
    @Bindable var model: LibraryViewModel
    @State private var offset: CGSize = .zero
    @State private var image: UIImage?
    @State private var player: AVPlayer?

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                if let id = model.triage.currentID, let record = model.records.first(where: { $0.id == id }) {
                    card(record: record)
                        .offset(offset)
                        .rotationEffect(.degrees(Double(offset.width / 22)))
                        .gesture(drag)
                } else {
                    Image(systemName: "checkmark")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(Theme.muted)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            progressBar
                .padding(.horizontal, 18)
                .padding(.bottom, 78)
        }
        .background(Color.black)
        .onAppear { loadCurrent() }
        .onChange(of: model.triage.currentID) { _, _ in
            offset = .zero
            loadCurrent()
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }

    private var progressBar: some View {
        GeometryReader { geo in
            let total = max(model.filtered.count, 1)
            let progress = CGFloat(min(model.triage.index + 1, total)) / CGFloat(total)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.12))
                Capsule()
                    .fill(Color.white)
                    .frame(width: max(8, geo.size.width * progress))
            }
        }
        .frame(height: 3)
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = value.translation
            }
            .onEnded { value in
                let left = value.translation.width < -110
                let right = value.translation.width > 110
                let down = value.translation.height > 120 && abs(value.translation.width) < 90
                if left || down {
                    flyAway(CGSize(width: left ? -420 : 0, height: down ? 520 : value.translation.height)) {
                        model.triageDecide(.delete)
                    }
                } else if right {
                    flyAway(CGSize(width: 420, height: value.translation.height)) {
                        model.triageDecide(.keep)
                    }
                } else {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        offset = .zero
                    }
                }
            }
    }

    private func card(record: MediaRecord) -> some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.white.opacity(0.04))
            if record.mediaKind == .video, let player {
                VideoPlayer(player: player)
                    .disabled(true)
            } else if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
            LinearGradient(
                colors: [.clear, .black.opacity(0.28)],
                startPoint: .center,
                endPoint: .bottom
            )
            HStack {
                Spacer()
                if record.mediaKind == .video {
                    Text(DurationFormat.pill(record.duration))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
            }
            .padding(12)
            Image(systemName: "chevron.down")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.7))
                .padding(.bottom, 10)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .padding(.horizontal, 12)
        .contentShape(Rectangle())
        .onTapGesture {
            if record.mediaKind == .video {
                if player?.timeControlStatus == .playing {
                    player?.pause()
                } else {
                    player?.play()
                }
            }
        }
    }

    private func flyAway(_ target: CGSize, then action: @escaping () -> Void) {
        withAnimation(.easeIn(duration: 0.18)) {
            offset = target
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            action()
            offset = .zero
        }
    }

    private func loadCurrent() {
        image = nil
        player?.pause()
        player = nil
        guard let id = model.triage.currentID, let asset = model.assets[id] else { return }
        if asset.mediaType == .video {
            let options = PHVideoRequestOptions()
            options.isNetworkAccessAllowed = true
            PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { item, _ in
                DispatchQueue.main.async {
                    if let item {
                        player = AVPlayer(playerItem: item)
                    }
                }
            }
        }
        ThumbnailStore.shared.requestFull(asset: asset) { loaded in
            image = loaded
        }
    }
}
