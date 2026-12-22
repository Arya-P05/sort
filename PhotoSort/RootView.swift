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
        VStack(spacing: 0) {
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
                .padding(.horizontal, 12)
                .padding(.top, 6)
            }

            FilterBarView(model: model)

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

            BottomBar(model: model)
        }
        .background(Theme.background)
        .fullScreenCover(item: viewerBinding) { record in
            MediaViewer(model: model, startID: record.id)
        }
        .sheet(isPresented: $model.showDatePicker) {
            DateFilterSheet(model: model)
                .presentationDetents([.height(168)])
                .presentationBackground(Color.black)
        }
        .sheet(isPresented: $model.showPlaces) {
            PlaceFilterSheet(model: model)
                .presentationDetents([.medium])
                .presentationBackground(Color.black)
        }
        .sheet(isPresented: $model.showAlbumPicker) {
            AlbumPickerView(model: model)
                .presentationDetents([.medium, .large])
                .presentationBackground(Color.black)
        }
        .sheet(isPresented: $model.showDriveStub) {
            DriveStubView()
                .presentationDetents([.height(180)])
                .presentationBackground(Color.black)
        }
        .confirmationDialog("Delete", isPresented: $model.confirmDelete, titleVisibility: .hidden) {
            Button("Delete \(model.staging.count)", role: .destructive) {
                Task { await model.commitDeletes() }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var viewerBinding: Binding<MediaRecord?> {
        Binding(
            get: {
                guard let id = model.viewerID else { return nil }
                return model.records.first { $0.id == id }
            },
            set: { model.viewerID = $0?.id }
        )
    }
}

struct BottomBar: View {
    @Bindable var model: LibraryViewModel

    var body: some View {
        HStack(spacing: 18) {
            IconButton(systemName: "square.grid.3x3", active: model.mode == .grid) {
                model.mode = .grid
            }
            IconButton(systemName: "rectangle.portrait.on.rectangle.portrait", active: model.mode == .triage) {
                model.enterTriage()
            }
            ZStack(alignment: .topTrailing) {
                IconButton(systemName: "trash", active: model.mode == .queue, tint: model.staging.isEmpty ? Theme.icon : Theme.danger) {
                    model.mode = .queue
                }
                if model.staging.count > 0 {
                    Text("\(model.staging.count)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Theme.danger)
                        .clipShape(Capsule())
                        .offset(x: 6, y: -4)
                }
            }
            if model.auth == .limited {
                IconButton(systemName: "plus") {
                    PhotoLibraryService.presentLimitedLibraryPicker()
                }
            }
            Spacer()
            if model.selecting {
                IconButton(systemName: "folder") {
                    model.groupSelected()
                }
                IconButton(systemName: "trash", tint: Theme.danger) {
                    model.stageSelected()
                }
                IconButton(systemName: "xmark") {
                    model.toggleSelectMode()
                }
            } else {
                IconButton(systemName: "checkmark.circle") {
                    model.toggleSelectMode()
                }
                IconButton(systemName: "cloud") {
                    model.showDriveStub = true
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.black)
    }
}
