import SwiftUI
import UIKit
import PhotoSortCore

struct TriageView: View {
    @Bindable var model: LibraryViewModel
    @State private var offset: CGSize = .zero
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.black
            if let id = model.triage.currentID, let record = model.records.first(where: { $0.id == id }) {
                card(record: record)
                    .offset(offset)
                    .rotationEffect(.degrees(Double(offset.width / 18)))
                    .gesture(drag)
                    .overlay(alignment: .top) { hint }
            } else {
                Image(systemName: "checkmark")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(Theme.muted)
            }

            VStack {
                Spacer()
                HStack(spacing: 22) {
                    IconButton(systemName: "arrow.uturn.backward") {
                        model.undoTriage()
                        loadCurrent()
                    }
                    IconButton(systemName: "trash", tint: Theme.danger) {
                        model.triageDecide(.delete)
                        resetCard()
                    }
                    IconButton(systemName: "folder", tint: Theme.group) {
                        model.triageDecide(.group)
                        resetCard()
                    }
                    IconButton(systemName: "checkmark", tint: Theme.keep) {
                        model.triageDecide(.keep)
                        resetCard()
                    }
                }
                .padding(.bottom, 12)
            }
        }
        .onAppear { loadCurrent() }
        .onChange(of: model.triage.currentID) { _, _ in
            loadCurrent()
        }
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { offset = $0.translation }
            .onEnded { value in
                if value.translation.width < -110 {
                    model.triageDecide(.delete)
                    resetCard()
                } else if value.translation.width > 110 {
                    model.triageDecide(.keep)
                    resetCard()
                } else if value.translation.height < -110 {
                    model.triageDecide(.group)
                    resetCard()
                } else {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        offset = .zero
                    }
                }
            }
    }

    @ViewBuilder
    private var hint: some View {
        if offset.width < -40 {
            Image(systemName: "trash")
                .foregroundStyle(Theme.danger)
                .padding(.top, 24)
        } else if offset.width > 40 {
            Image(systemName: "checkmark")
                .foregroundStyle(Theme.keep)
                .padding(.top, 24)
        } else if offset.height < -40 {
            Image(systemName: "folder")
                .foregroundStyle(Theme.group)
                .padding(.top, 24)
        }
    }

    private func card(record: MediaRecord) -> some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.05))
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
            if record.mediaKind == .video {
                Image(systemName: "play.fill")
                    .foregroundStyle(.white)
                    .padding(12)
            }
        }
        .frame(maxWidth: 420)
        .aspectRatio(0.72, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 18)
        .padding(.bottom, 56)
        .onTapGesture {
            model.viewerID = record.id
        }
    }

    private func resetCard() {
        offset = .zero
        loadCurrent()
    }

    private func loadCurrent() {
        image = nil
        guard let id = model.triage.currentID, let asset = model.assets[id] else { return }
        ThumbnailStore.shared.request(asset: asset, side: 420) { loaded in
            image = loaded
        }
    }
}
