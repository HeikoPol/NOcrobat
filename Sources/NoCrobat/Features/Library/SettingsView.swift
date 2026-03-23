import SwiftUI

struct SettingsView: View {
    @AppStorage("defaultClassification") private var defaultClassification = "General"
    @AppStorage("defaultPrivacy") private var defaultPrivacy = "Standard"
    @AppStorage("thumbnailQuality") private var thumbnailQuality = 1.0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacingLG) {
                Text("Settings")
                    .font(Theme.titleFont)
                    .foregroundColor(Theme.textPrimary)

                // General section
                settingsSection("General") {
                    VStack(alignment: .leading, spacing: Theme.spacingMD) {
                        settingRow("Default Classification") {
                            Picker("", selection: $defaultClassification) {
                                ForEach(["General", "Legal", "Financial", "Medical", "Personal", "Business"], id: \.self) {
                                    Text($0)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 150)
                        }

                        settingRow("Default Privacy Level") {
                            Picker("", selection: $defaultPrivacy) {
                                ForEach(["Public", "Standard", "Confidential", "Restricted"], id: \.self) {
                                    Text($0)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 150)
                        }
                    }
                }

                // Storage section
                settingsSection("Storage") {
                    VStack(alignment: .leading, spacing: Theme.spacingMD) {
                        settingRow("Vault Location") {
                            Text("~/Library/Application Support/NoCrobat/")
                                .font(Theme.monoFont)
                                .foregroundColor(Theme.textSecondary)
                        }

                        settingRow("Thumbnail Quality") {
                            HStack {
                                Slider(value: $thumbnailQuality, in: 0.5...2.0, step: 0.25)
                                    .frame(width: 150)
                                    .tint(Theme.accent)
                                Text(String(format: "%.0f%%", thumbnailQuality * 100))
                                    .font(Theme.monoFont)
                                    .foregroundColor(Theme.textSecondary)
                                    .frame(width: 40)
                            }
                        }
                    }
                }

                // About section
                settingsSection("About") {
                    VStack(alignment: .leading, spacing: Theme.spacingSM) {
                        Text("NoCrobat")
                            .font(Theme.headlineFont)
                            .foregroundColor(Theme.textPrimary)
                        Text("Version 1.0.0")
                            .font(Theme.bodyFont)
                            .foregroundColor(Theme.textSecondary)
                        Text("A native macOS PDF tool")
                            .font(Theme.bodyFont)
                            .foregroundColor(Theme.textMuted)
                    }
                }
            }
            .padding(Theme.spacingXL)
        }
        .background(Theme.background)
    }

    private func settingsSection<Content: View>(_ title: String, @ViewBuilder content: @escaping () -> Content) -> some View {
        CardView {
            VStack(alignment: .leading, spacing: Theme.spacingMD) {
                Text(title)
                    .font(Theme.headlineFont)
                    .foregroundColor(Theme.textPrimary)

                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func settingRow<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(label)
                .font(Theme.bodyFont)
                .foregroundColor(Theme.textSecondary)

            Spacer()

            content()
        }
    }
}
