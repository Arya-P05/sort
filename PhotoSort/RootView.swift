import SwiftUI
import PhotoSortCore

struct RootView: View {
    @State private var model = LibraryViewModel()

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            switch model.auth {
            case .unknown:
                ProgressView()
                    .tint(.white)
            case .denied:
                PermissionFallback(model: model)
            case .allowed, .limited:
                LibraryShell(model: model)
            }
        }
        .task {
            await model.start()
        }
        .alert("Photos", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}

struct PermissionFallback: View {
    @Bindable var model: LibraryViewModel

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(Theme.muted)
            Text("Allow Photos")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.icon)
            Button {
                model.openSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 44, height: 44)
                    .background(Color.white)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }
}

struct LibraryShell: View {
    @Bindable var model: LibraryViewModel

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 8)

                if model.showProgress {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(Color.white.opacity(0.7))
                                .frame(width: max(4, geo.size.width * model.analysisProgress))
                        }
                    }
                    .frame(height: 2)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 6)
                }

                Group {
                    switch model.mode {
                    case .grid:
                        LibraryGridView(model: model)
                    case .triage:
                        TriageView(model: model)
                    case .queue:
                        DeleteQueueView(model: model)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .zIndex(0)

            if model.showFilterSheet {
                FilterSheetView(model: model)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(20)
            }
        }
        .overlay(alignment: .bottom) {
            if model.mode != .queue && !model.showFilterSheet {
                bottomDock
                    .padding(.bottom, 10)
                    .zIndex(10)
            }
        }
        .background(Theme.background)
        .animation(.easeOut(duration: 0.22), value: model.showFilterSheet)
        .sheet(isPresented: $model.showAlbumPicker) {
            AlbumPickerView(model: model)
                .presentationDetents([.medium, .large])
                .presentationBackground(Color.black)
        }
        .sheet(isPresented: $model.showDriveStub) {
            DriveStubView()
                .presentationDetents([.height(180)])
                .presentationBackground(Color.black)
                .onDisappear {
                    model.sourceTab = .photos
                }
        }
        .confirmationDialog("Delete", isPresented: $model.confirmDelete, titleVisibility: .hidden) {
            Button("Delete \(model.staging.count)", role: .destructive) {
                Task { await model.commitDeletes() }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder
    private var topBar: some View {
        switch model.mode {
        case .triage:
            HStack {
                CircleIconButton(systemName: "square.grid.2x2") {
                    model.exitTriage()
                }
                Spacer()
                Text(triageIndexLabel)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.muted)
                Spacer()
                if let id = model.triage.currentID,
                   let record = model.records.first(where: { $0.id == id }) {
                    CircleIconButton(systemName: record.isFavorite ? "heart.fill" : "heart") {
                        model.toggleFavorite(id: id)
                    }
                }
                TrashCapsule(count: model.staging.count, sizeLabel: model.stagedSizeLabel) {
                    model.openQueue()
                }
            }
        case .queue:
            HStack {
                CircleIconButton(systemName: "square.grid.2x2") {
                    model.mode = .grid
                }
                Spacer()
                Text("\(model.staging.count)")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.muted)
                Spacer()
                CircleIconButton(systemName: "xmark") {
                    model.mode = .grid
                }
            }
        case .grid:
            HStack {
                if model.selecting {
                    SourceToggle(
                        selected: model.sourceTab,
                        photosConnected: model.auth == .allowed || model.auth == .limited,
                        driveConnected: model.drive.isAvailable
                    ) { model.selectSource($0) }
                    Spacer()
                    Text("\(model.selectedIDs.count)")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white)
                    Spacer()
                    CircleIconButton(systemName: "xmark") {
                        model.exitSelectMode()
                    }
                } else {
                    SourceToggle(
                        selected: model.sourceTab,
                        photosConnected: false,
                        driveConnected: false
                    ) { model.selectSource($0) }
                    Spacer()
                    Text(formattedCount(model.filtered.count))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    HStack(spacing: 8) {
                        CircleIconButton(systemName: "square.grid.2x2") {
                            model.cycleGridDensity()
                        }
                        CircleIconButton(systemName: "arrow.up.arrow.down") {
                            model.toggleSort()
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var bottomDock: some View {
        if model.mode == .triage {
            FloatingDock {
                HStack(spacing: 16) {
                    CircleIconButton(systemName: "arrow.uturn.backward", fill: .clear, bordered: false) {
                        model.undoTriage()
                    }
                    CircleIconButton(
                        systemName: "trash",
                        fill: Theme.dangerSoft,
                        tint: Color(red: 1.0, green: 0.45, blue: 0.42),
                        bordered: false
                    ) {
                        model.triageDecide(.delete)
                    }
                    CircleIconButton(systemName: "folder.badge.plus", fill: .clear, bordered: false) {
                        model.triageDecide(.group)
                    }
                    Button {
                        model.triageDecide(.keep)
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(width: 40, height: 40)
                            .background(Color.white)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
        } else if model.selecting {
            HStack {
                FloatingDock {
                    HStack(spacing: 14) {
                        CircleIconButton(systemName: "folder.badge.plus", fill: .clear, bordered: false) {
                            model.groupSelected()
                        }
                        CircleIconButton(
                            systemName: "trash",
                            fill: Theme.dangerSoft,
                            tint: Color(red: 1.0, green: 0.45, blue: 0.42),
                            bordered: false
                        ) {
                            model.stageSelected()
                        }
                    }
                }
                Spacer()
                TrashCapsule(count: model.staging.count, sizeLabel: model.stagedSizeLabel) {
                    model.openQueue()
                }
            }
            .padding(.horizontal, 16)
        } else if model.mode == .grid {
            FloatingDock {
                HStack(spacing: 16) {
                    ZStack(alignment: .topTrailing) {
                        CircleIconButton(systemName: "slider.horizontal.3", fill: .clear, bordered: false) {
                            model.openFilterSheet()
                        }
                        if model.filtersActive {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 6, height: 6)
                                .offset(x: 1, y: 1)
                        }
                    }
                    CircleIconButton(systemName: "rectangle.portrait.on.rectangle.portrait", fill: .clear, bordered: false) {
                        model.enterTriage()
                    }
                    CircleIconButton(systemName: "checkmark.circle", fill: .clear, bordered: false) {
                        model.toggleSelectMode()
                    }
                    Rectangle()
                        .fill(Theme.hairline)
                        .frame(width: 1, height: 22)
                    Button {
                        model.openQueue()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "trash")
                            if model.staging.count > 0 {
                                Text("\(model.staging.count)")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                        }
                        .foregroundStyle(Color(red: 1.0, green: 0.38, blue: 0.36))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var triageIndexLabel: String {
        let total = model.filtered.count
        if model.triage.isFinished || total == 0 {
            return "\(total) / \(total)"
        }
        let current = min(model.triage.index + 1, max(total, 1))
        return "\(current) / \(total)"
    }

    private func formattedCount(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
