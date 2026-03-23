import SwiftUI

enum Theme {
    // MARK: - Colors
    static let background = Color(hex: 0x0B0B12)
    static let surface = Color(hex: 0x14141F)
    static let surfaceLight = Color(hex: 0x1A1A2A)
    static let border = Color(hex: 0x1E1E2E)
    static let borderLight = Color(hex: 0x2A2A3E)

    static let accent = Color(hex: 0x4F46E5)
    static let accentHover = Color(hex: 0x6366F1)
    static let accentMuted = Color(hex: 0x4F46E5).opacity(0.2)

    static let textPrimary = Color.white
    static let textSecondary = Color(hex: 0x8888AA)
    static let textMuted = Color(hex: 0x555577)

    static let success = Color(hex: 0x22C55E)
    static let warning = Color(hex: 0xEAB308)
    static let error = Color(hex: 0xEF4444)

    // MARK: - Fonts
    static let titleFont = Font.system(size: 24, weight: .bold)
    static let headlineFont = Font.system(size: 18, weight: .semibold)
    static let bodyFont = Font.system(size: 14, weight: .regular)
    static let captionFont = Font.system(size: 12, weight: .regular)
    static let smallFont = Font.system(size: 11, weight: .regular)
    static let monoFont = Font.system(size: 13, weight: .regular, design: .monospaced)

    // MARK: - Spacing
    static let spacingXS: CGFloat = 4
    static let spacingSM: CGFloat = 8
    static let spacingMD: CGFloat = 16
    static let spacingLG: CGFloat = 24
    static let spacingXL: CGFloat = 32

    // MARK: - Corner Radius
    static let cornerRadius: CGFloat = 8
    static let cornerRadiusLG: CGFloat = 12
    static let cornerRadiusSM: CGFloat = 6
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
