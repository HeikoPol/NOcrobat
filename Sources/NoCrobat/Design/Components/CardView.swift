import SwiftUI

struct CardView<Content: View>: View {
    var padding: CGFloat = Theme.spacingMD
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(padding)
        .background(Theme.surface)
        .cornerRadius(Theme.cornerRadiusLG)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadiusLG)
                .stroke(Theme.border, lineWidth: 1)
        )
    }
}
