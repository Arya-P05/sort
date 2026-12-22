import AVFoundation
import Photos
import SwiftUI
import UIKit
import PhotoSortCore

struct TriageView: View {
    @Bindable var model: LibraryViewModel
    @State private var offset: CGSize = .zero
    @State private var image: UIImage?
    @State private var player: AVPlayer?
    @State private var crossedCommitThreshold = false

    private let horizontalCommitDistance: CGFloat = 110
    private let verticalCommitDistance: CGFloat = 120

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
            crossedCommitThreshold = false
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
                updateThresholdHaptic(for: value.translation)
            }
            .onEnded { value in
                let decision = commitDecision(for: value.translation)
                switch decision {
                case .keep:
                    flyAway(CGSize(width: 420, height: value.translation.height)) {
                        model.triageDecide(.keep)
                    }
                case .delete:
                    let flyX: CGFloat = value.translation.width < 0 ? -420 : 0
                    let flyY: CGFloat = abs(value.translation.width) < abs(value.translation.height) ? 520 : value.translation.height
                    flyAway(CGSize(width: flyX, height: flyY)) {
                        model.triageDecide(.delete)
                    }
                case .none:
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        offset = .zero
                    }
                    crossedCommitThreshold = false
                case .some(.group):
                    <#code#>
                }
            }
    }

    private var keepProgress: CGFloat {
        min(1, max(0, offset.width / horizontalCommitDistance))
    }

    private var deleteProgress: CGFloat {
        min(1, max(0, -offset.width / horizontalCommitDistance))
    }

    private func card(record: MediaRecord) -> some View {
        ZStack(alignment: .bottom) {
            Color.black
            media(record: record)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            swipeFade
            LinearGradient(
                colors: [.clear, .black.opacity(0.28)],
                startPoint: .center,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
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

    @ViewBuilder
    private func media(record: MediaRecord) -> some View {
        if record.mediaKind == .video, let player {
            AspectFitPlayerView(player: player)
        } else if let image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        }
    }

    private var swipeFade: some View {
        ZStack {
            if keepProgress > 0 {
                LinearGradient(
                    colors: [
                        Color.clear,
                        Color(red: 0.18, green: 0.78, blue: 0.38).opacity(0.72 * keepProgress)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
            if deleteProgress > 0 {
                LinearGradient(
                    colors: [
                        Color(red: 0.86, green: 0.18, blue: 0.18).opacity(0.72 * deleteProgress),
                        Color.clear
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
        }
        .allowsHitTesting(false)
    }

    private func commitDecision(for translation: CGSize) -> TriageDecision? {
        let horizontal = abs(translation.width) >= abs(translation.height)
        if horizontal && translation.width > horizontalCommitDistance {
            return .keep
        }
        if horizontal && translation.width < -horizontalCommitDistance {
            return .delete
        }
        if !horizontal && translation.height > verticalCommitDistance {
            return .delete
        }
        return nil
    }

    private func updateThresholdHaptic(for translation: CGSize) {
        let past = commitDecision(for: translation) != nil
        if past && !crossedCommitThreshold {
            crossedCommitThreshold = true
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        } else if !past {
            crossedCommitThreshold = false
        }
    }

    private func flyAway(_ target: CGSize, then action: @escaping () -> Void) {
        withAnimation(.easeIn(duration: 0.18)) {
            offset = target
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            action()
            offset = .zero
            crossedCommitThreshold = false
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

struct AspectFitPlayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        view.backgroundColor = .black
        view.isUserInteractionEnabled = false
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ uiView: PlayerView, context: Context) {
        uiView.playerLayer.player = player
        uiView.playerLayer.videoGravity = .resizeAspect
    }

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }

        var playerLayer: AVPlayerLayer {
            layer as! AVPlayerLayer
        }
    }
}
