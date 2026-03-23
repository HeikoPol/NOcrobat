import SwiftUI

struct NewSessionView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var dataStore: DataStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedBlueprint: Blueprint = .importPDF

    enum Blueprint: String, CaseIterable, Identifiable {
        case importPDF = "Import PDF"
        case mergePDFs = "Merge PDFs"
        case scanDocument = "Scan & OCR"
        case createSignature = "Create Signature"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .importPDF: return "doc.badge.plus"
            case .mergePDFs: return "doc.on.doc"
            case .scanDocument: return "doc.text.viewfinder"
            case .createSignature: return "signature"
            }
        }

        var description: String {
            switch self {
            case .importPDF: return "Import a PDF into your library for viewing, annotating, and organizing."
            case .mergePDFs: return "Combine multiple PDF files into a single document."
            case .scanDocument: return "Run OCR on an image-based PDF to make text searchable."
            case .createSignature: return "Draw or import a signature for use on documents."
            }
        }
    }

    var body: some View {
        VStack(spacing: Theme.spacingLG) {
            HStack {
                Text("New Session")
                    .font(Theme.titleFont)
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark").foregroundColor(Theme.textSecondary)
                }
                .buttonStyle(.plain)
            }

            Text("Choose a workflow")
                .font(Theme.bodyFont)
                .foregroundColor(Theme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Theme.spacingMD) {
                ForEach(Blueprint.allCases) { blueprint in
                    BlueprintCard(blueprint: blueprint, isSelected: selectedBlueprint == blueprint)
                        .onTapGesture { selectedBlueprint = blueprint }
                }
            }

            Spacer()

            HStack {
                ActionButton(title: "Cancel", style: .ghost) { dismiss() }
                Spacer()
                ActionButton(title: "Continue", icon: "arrow.right") { startSession() }
            }
        }
        .padding(Theme.spacingXL)
        .frame(width: 550, height: 450)
        .background(Theme.surface)
    }

    private func startSession() {
        // Capture references before dismissing the sheet, since environment
        // objects may become invalid after the view is removed from the hierarchy.
        let appState = self.appState
        let dataStore = self.dataStore
        let blueprint = selectedBlueprint

        // Dismiss the sheet first, then schedule the follow-up action
        // after the dismissal animation completes.
        dismiss()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            switch blueprint {
            case .importPDF:
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.pdf]
                panel.allowsMultipleSelection = true
                guard panel.runModal() == .OK else { return }
                let urls = panel.urls
                Task { @MainActor in
                    for url in urls {
                        await Self.importAndSetup(url: url, appState: appState, dataStore: dataStore)
                    }
                }

            case .mergePDFs:
                appState.selectedSidebarItem = .binder

            case .scanDocument:
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.pdf]
                guard panel.runModal() == .OK, let url = panel.url else { return }
                // Import and open in editor
                Task { @MainActor in
                    await Self.importAndSetup(url: url, appState: appState, dataStore: dataStore)
                }

            case .createSignature:
                appState.selectedSidebarItem = .signatures
            }
        }
    }

    /// Static method so it doesn't depend on the view's (possibly stale) environment.
    @MainActor
    private static func importAndSetup(url: URL, appState: AppState, dataStore: DataStore) async {
        do {
            let result = try await FileManagerService.shared.importPDF(from: url)

            let artifact = Artifact(
                name: url.deletingPathExtension().lastPathComponent,
                fileURL: result.url.absoluteString,
                pageCount: result.pageCount,
                fileSize: result.fileSize
            )
            dataStore.addArtifact(artifact)
            appState.showDocumentSetup(for: result.url)
        } catch {
            print("Import failed: \(error)")
        }
    }
}

struct BlueprintCard: View {
    let blueprint: NewSessionView.Blueprint
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacingSM) {
            Image(systemName: blueprint.icon)
                .font(.system(size: 24))
                .foregroundColor(isSelected ? Theme.accent : Theme.textSecondary)

            Text(blueprint.rawValue)
                .font(Theme.bodyFont)
                .fontWeight(.medium)
                .foregroundColor(Theme.textPrimary)

            Text(blueprint.description)
                .font(Theme.smallFont)
                .foregroundColor(Theme.textMuted)
                .lineLimit(3)
        }
        .padding(Theme.spacingMD)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isSelected ? Theme.accentMuted : Theme.surfaceLight)
        .cornerRadius(Theme.cornerRadiusLG)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadiusLG)
                .stroke(isSelected ? Theme.accent : Theme.border, lineWidth: isSelected ? 2 : 1)
        )
    }
}
