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
    @State private var isScrubbing = false

    private let horizontalCommitDistance: CGFloat = 110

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
            isScrubbing = false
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
            let decided = min(model.triage.decidedCount, total)
            let progress = CGFloat(decided) / CGFloat(total)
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
                guard !isScrubbing else { return }
                offset = value.translation
                updateThresholdHaptic(for: value.translation)
            }
            .onEnded { value in
                guard !isScrubbing else {
                    offset = .zero
                    crossedCommitThreshold = false
                    return
                }
                let decision = commitDecision(for: value.translation)
                switch decision {
                case .keep:
                    flyAway(CGSize(width: 420, height: value.translation.height)) {
                        model.triageDecide(.keep)
                    }
                case .delete:
                    flyAway(CGSize(width: -420, height: value.translation.height)) {
                        model.triageDecide(.delete)
                    }
                default:
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        offset = .zero
                    }
                    crossedCommitThreshold = false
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
            if record.mediaKind == .video, let player {
                VideoScrubberBar(
                    player: player,
                    fallbackDuration: record.duration,
                    onScrubbingChanged: { scrubbing in
                        isScrubbing = scrubbing
                        if scrubbing {
                            offset = .zero
                            crossedCommitThreshold = false
                        }
                    }
                )
                .id(ObjectIdentifier(player))
                .padding(.horizontal, 14)
                .padding(.bottom, 28)
            }
            Image(systemName: "chevron.down")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.7))
                .padding(.bottom, 10)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .padding(.horizontal, 12)
        .contentShape(Rectangle())
        .onTapGesture {
            guard !isScrubbing else { return }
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
        guard abs(translation.width) >= abs(translation.height) else { return nil }
        if translation.width > horizontalCommitDistance {
            return .keep
        }
        if translation.width < -horizontalCommitDistance {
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

struct VideoScrubberBar: View {
    let player: AVPlayer
    var fallbackDuration: TimeInterval = 0
    var onScrubbingChanged: (Bool) -> Void = { _ in }

    @State private var current: Double = 0
    @State private var duration: Double = 0
    @State private var isScrubbing = false
    @State private var isPlaying = false
    @State private var isMuted = false
    @State private var resumeAfterScrub = false
    @State private var observer: Any?

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    togglePlayback()
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)

                Text(VideoScrub.label(current: current, duration: resolvedDuration))
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.82))

                Spacer(minLength: 8)

                Button {
                    player.isMuted.toggle()
                    isMuted = player.isMuted
                } label: {
                    Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
            }

            GeometryReader { geo in
                let width = max(geo.size.width, 1)
                let progress = VideoScrub.progress(time: current, duration: resolvedDuration)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.18))
                        .frame(height: 3)
                    Capsule()
                        .fill(Color.white)
                        .frame(width: max(3, width * progress), height: 3)
                    Circle()
                        .fill(Color.white)
                        .frame(width: isScrubbing ? 14 : 10, height: isScrubbing ? 14 : 10)
                        .offset(x: max(0, width * progress - (isScrubbing ? 7 : 5)))
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .highPriorityGesture(scrubGesture(width: width))
            }
            .frame(height: 22)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onAppear { startObserving() }
        .onDisappear { stopObserving() }
    }

    private var resolvedDuration: Double {
        if duration.isFinite, duration > 0 { return duration }
        return max(0, fallbackDuration)
    }

    private func scrubGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !isScrubbing {
                    isScrubbing = true
                    resumeAfterScrub = player.timeControlStatus == .playing
                    player.pause()
                    onScrubbingChanged(true)
                }
                seek(to: VideoScrub.progress(locationX: value.location.x, width: width), exact: false)
            }
            .onEnded { value in
                seek(to: VideoScrub.progress(locationX: value.location.x, width: width), exact: true)
                isScrubbing = false
                onScrubbingChanged(false)
                if resumeAfterScrub {
                    player.play()
                }
                resumeAfterScrub = false
            }
    }

    private func seek(to progress: Double, exact: Bool) {
        let seconds = VideoScrub.time(progress: progress, duration: resolvedDuration)
        current = seconds
        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        let tolerance = exact ? CMTime.zero : CMTime(seconds: 0.05, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: tolerance, toleranceAfter: tolerance)
    }

    private func togglePlayback() {
        if player.timeControlStatus == .playing {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }

    private func startObserving() {
        duration = finiteDuration() ?? fallbackDuration
        current = finiteSeconds(player.currentTime()) ?? 0
        isPlaying = player.timeControlStatus == .playing
        isMuted = player.isMuted
        let interval = CMTime(seconds: 0.05, preferredTimescale: 600)
        observer = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
            if !isScrubbing {
                current = finiteSeconds(time) ?? current
            }
            if let nextDuration = finiteDuration() {
                duration = nextDuration
            }
            isPlaying = player.timeControlStatus == .playing
            isMuted = player.isMuted
        }
    }

    private func stopObserving() {
        if let observer {
            player.removeTimeObserver(observer)
            self.observer = nil
        }
    }

    private func finiteDuration() -> Double? {
        guard let item = player.currentItem else { return nil }
        return finiteSeconds(item.duration)
    }

    private func finiteSeconds(_ time: CMTime) -> Double? {
        let seconds = time.seconds
        guard seconds.isFinite, seconds >= 0 else { return nil }
        return seconds
    }
}
