import SwiftUI
import PhotoSortCore

enum Theme {
    static let background = Color.black
    static let icon = Color.white
    static let muted = Color.white.opacity(0.38)
    static let hairline = Color.white.opacity(0.12)
    static let danger = Color(red: 1, green: 0.27, blue: 0.23)
    static let keep = Color(red: 0.20, green: 0.78, blue: 0.35)
    static let group = Color(red: 0.35, green: 0.62, blue: 1.0)

    static func color(for bucket: ColorBucket) -> Color {
        let swatch = bucket.swatch
        return Color(red: swatch.r, green: swatch.g, blue: swatch.b)
    }
}

struct IconButton: View {
    let systemName: String
    var active: Bool = false
    var tint: Color = Theme.icon
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(active ? Color.black : tint)
                .frame(width: 36, height: 36)
                .background(active ? Color.white : Color.white.opacity(0.08))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }
}
