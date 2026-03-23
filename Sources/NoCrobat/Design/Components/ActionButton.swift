import SwiftUI

struct ActionButton: View {
    let title: String
    var icon: String? = nil
    var style: ActionButtonStyle = .primary
    let action: () -> Void

    enum ActionButtonStyle {
        case primary, secondary, ghost, destructive
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.spacingSM) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 13))
                }
                Text(title)
                    .font(Theme.bodyFont)
            }
            .padding(.horizontal, Theme.spacingMD)
            .padding(.vertical, Theme.spacingSM)
            .frame(minHeight: 32)
            .background(backgroundColor)
            .foregroundColor(foregroundColor)
            .cornerRadius(Theme.cornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .stroke(borderColor, lineWidth: style == .secondary ? 1 : 0)
            )
        }
        .buttonStyle(.plain)
    }

    private var backgroundColor: Color {
        switch style {
        case .primary: return Theme.accent
        case .secondary: return Color.clear
        case .ghost: return Color.clear
        case .destructive: return Theme.error
        }
    }

    private var foregroundColor: Color {
        switch style {
        case .primary: return .white
        case .secondary: return Theme.textPrimary
        case .ghost: return Theme.textSecondary
        case .destructive: return .white
        }
    }

    private var borderColor: Color {
        switch style {
        case .secondary: return Theme.border
        default: return Color.clear
        }
    }
}
