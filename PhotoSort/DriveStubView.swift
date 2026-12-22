import SwiftUI

struct DriveStubView: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "cloud")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Theme.muted)
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
}
