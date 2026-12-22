import SwiftUI
import PhotoSortCore

enum Theme {
    static let background = Color.black
    static let icon = Color.white
    static let muted = Color.white.opacity(0.42)
    static let hairline = Color.white.opacity(0.14)
    static let dockFill = Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255)
    static let dockStroke = Color.white.opacity(0.12)
    static let danger = Color(red: 0.72, green: 0.18, blue: 0.18)
    static let dangerSoft = Color(red: 0.42, green: 0.12, blue: 0.12)
    static let keep = Color.white

    static let filterSwatches: [ColorBucket] = [
        .red, .orange, .yellow, .green, .teal, .blue, .white, .black
    ]

    static func color(for bucket: ColorBucket) -> Color {
        let swatch = bucket.swatch
        return Color(red: swatch.r, green: swatch.g, blue: swatch.b)
    }
}

struct CircleIconButton: View {
    let systemName: String
    var fill: Color = Color.white.opacity(0.08)
    var tint: Color = .white
    var size: CGFloat = 36
    var bordered: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .background(fill)
                .clipShape(Circle())
                .overlay {
                    if bordered {
                        Circle().stroke(Theme.hairline, lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
    }
}

struct FloatingDock<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Theme.dockFill)
            .clipShape(Capsule())
            .overlay {
                Capsule().stroke(Theme.dockStroke, lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.55), radius: 18, y: 8)
    }
}

struct SourceToggle: View {
    var selected: LibrarySourceTab
    var photosConnected: Bool
    var driveConnected: Bool
    let onSelect: (LibrarySourceTab) -> Void

    var body: some View {
        HStack(spacing: 0) {
            sourceButton(.photos, icon: "photo.on.rectangle", connected: photosConnected)
            sourceButton(.drive, icon: "externaldrive", connected: driveConnected)
        }
        .padding(3)
        .background(Color.white.opacity(0.08))
        .clipShape(Capsule())
        .overlay {
            Capsule().stroke(Theme.hairline, lineWidth: 1)
        }
    }

    private func sourceButton(_ tab: LibrarySourceTab, icon: String, connected: Bool) -> some View {
        Button {
            onSelect(tab)
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(selected == tab ? Color.black : Color.white.opacity(0.7))
                    .frame(width: 34, height: 28)
                    .background(selected == tab ? Color.white : Color.clear)
                    .clipShape(Capsule())
                if connected {
                    Circle()
                        .fill(Color(red: 0.30, green: 0.85, blue: 0.39))
                        .frame(width: 6, height: 6)
                        .offset(x: 1, y: 1)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

struct SegmentToggle: View {
    let leftIcon: String
    let rightIcon: String
    var leftActive: Bool
    var rightActive: Bool
    let onLeft: () -> Void
    let onRight: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            segment(icon: leftIcon, active: leftActive, action: onLeft)
            segment(icon: rightIcon, active: rightActive, action: onRight)
        }
        .padding(4)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        }
    }

    private func segment(icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(active ? Color.black : Color.white.opacity(0.7))
                .frame(width: 52, height: 36)
                .background(active ? Color.white : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct TrashCapsule: View {
    let count: Int
    var sizeLabel: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .semibold))
                if let sizeLabel, count > 0 {
                    Text("\(count) · \(sizeLabel)")
                        .font(.system(size: 13, weight: .semibold))
                } else if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 13, weight: .semibold))
                }
            }
            .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.42))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.dangerSoft)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
