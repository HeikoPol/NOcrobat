import SwiftUI

struct TagChip: View {
    let name: String
    var color: Color = Theme.accent
    var removable: Bool = false
    var onRemove: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: Theme.spacingXS) {
            Text(name)
                .font(Theme.smallFont)
                .foregroundColor(color)

            if removable, let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(color.opacity(0.7))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Theme.spacingSM)
        .padding(.vertical, Theme.spacingXS)
        .background(color.opacity(0.15))
        .cornerRadius(Theme.cornerRadiusSM)
    }
}
