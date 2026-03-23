import SwiftUI
import PDFKit

struct LibraryView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var dataStore: DataStore
    @State private var viewMode: ViewMode = .grid

    enum ViewMode {
        case grid, list
    }

    var filteredArtifacts: [Artifact] {
        let sorted = dataStore.artifacts.sorted { $0.dateModified > $1.dateModified }
        if appState.searchText.isEmpty { return sorted }
        return sorted.filter {
            $0.name.localizedCaseInsensitiveContains(appState.searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Library")
                    .font(Theme.titleFont)
                    .foregroundColor(Theme.textPrimary)

                Spacer()

                SearchBar(text: $appState.searchText, placeholder: "Search artifacts...")
                    .frame(maxWidth: 300)

                HStack(spacing: Theme.spacingSM) {
                    Button(action: { viewMode = .grid }) {
                        Image(systemName: "square.grid.2x2")
                            .foregroundColor(viewMode == .grid ? Theme.accent : Theme.textSecondary)
                    }
                    .buttonStyle(.plain)

                    Button(action: { viewMode = .list }) {
                        Image(systemName: "list.bullet")
                            .foregroundColor(viewMode == .list ? Theme.accent : Theme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }

                ActionButton(title: "Import PDF", icon: "doc.badge.plus", action: importPDF)
            }
            .padding(Theme.spacingLG)

            // Recent artifacts
            if !dataStore.artifacts.isEmpty {
                VStack(alignment: .leading, spacing: Theme.spacingSM) {
                    Text("Recent")
                        .font(Theme.headlineFont)
                        .foregroundColor(Theme.textSecondary)
                        .padding(.horizontal, Theme.spacingLG)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Theme.spacingMD) {
                            ForEach(Array(filteredArtifacts.prefix(5))) { artifact in
                                RecentArtifactCard(artifact: artifact) {
                                    openArtifact(artifact)
                                }
                            }
                        }
                        .padding(.horizontal, Theme.spacingLG)
                    }
                }
                .padding(.bottom, Theme.spacingMD)
            }

            Divider().background(Theme.border)

            // Content
            if filteredArtifacts.isEmpty {
                emptyState
            } else {
                switch viewMode {
                case .grid: gridView
                case .list: listView
                }
            }
        }
        .background(Theme.background)
    }

    private var emptyState: some View {
        VStack(spacing: Theme.spacingMD) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 48))
                .foregroundColor(Theme.textMuted)

            Text("No artifacts yet")
                .font(Theme.headlineFont)
                .foregroundColor(Theme.textSecondary)

            Text("Import a PDF to get started")
                .font(Theme.bodyFont)
                .foregroundColor(Theme.textMuted)

            ActionButton(title: "Import PDF", icon: "doc.badge.plus", action: importPDF)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var gridView: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 180, maximum: 220), spacing: Theme.spacingMD)],
                spacing: Theme.spacingMD
            ) {
                ForEach(filteredArtifacts) { artifact in
                    ArtifactCardView(artifact: artifact)
                        .onTapGesture { openArtifact(artifact) }
                        .contextMenu { artifactContextMenu(artifact) }
                }
            }
            .padding(Theme.spacingLG)
        }
    }

    private var listView: some View {
        List {
            ForEach(filteredArtifacts) { artifact in
                ArtifactListRow(artifact: artifact)
                    .onTapGesture { openArtifact(artifact) }
                    .contextMenu { artifactContextMenu(artifact) }
                    .listRowBackground(Theme.surface)
            }
        }
        .listStyle(.plain)
    }

    @ViewBuilder
    private func artifactContextMenu(_ artifact: Artifact) -> some View {
        Button("Open") { openArtifact(artifact) }
        Divider()
        Button("Edit Details") {
            if let url = artifact.url {
                appState.showDocumentSetup(for: url)
            }
        }
        Divider()
        Button("Delete", role: .destructive) { deleteArtifact(artifact) }
    }

    private func importPDF() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.message = "Select PDF files to import"

        guard panel.runModal() == .OK else { return }

        let urls = panel.urls
        Task { @MainActor in
            for url in urls {
                await importFile(at: url)
            }
        }
    }

    private func importFile(at url: URL) async {
        do {
            let result = try await FileManagerService.shared.importPDF(from: url)
            let thumbnail = await ThumbnailService.shared.generateThumbnail(for: result.url)

            // Save thumbnail to disk
            var thumbnailPath: String?
            if let thumbnail {
                let vault = try await FileManagerService.shared.vaultURL
                let thumbDir = vault.appendingPathComponent("thumbnails")
                try? FileManager.default.createDirectory(at: thumbDir, withIntermediateDirectories: true)
                let thumbFile = thumbDir.appendingPathComponent(UUID().uuidString + ".tiff")
                if let data = thumbnail.tiffRepresentation {
                    try? data.write(to: thumbFile)
                    thumbnailPath = thumbFile.absoluteString
                }
            }

            let artifact = Artifact(
                name: url.deletingPathExtension().lastPathComponent,
                fileURL: result.url.absoluteString,
                pageCount: result.pageCount,
                fileSize: result.fileSize
            )
            artifact.thumbnailPath = thumbnailPath
            dataStore.addArtifact(artifact)
        } catch {
            print("Import failed: \(error)")
        }
    }

    private func openArtifact(_ artifact: Artifact) {
        guard let url = artifact.url else { return }
        appState.openEditor(url: url, name: artifact.name)
    }

    private func deleteArtifact(_ artifact: Artifact) {
        if let url = artifact.url {
            Task { try? await FileManagerService.shared.deleteFile(at: url) }
        }
        dataStore.deleteArtifact(artifact)
    }
}

// MARK: - Subviews

struct RecentArtifactCard: View {
    let artifact: Artifact
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            CardView(padding: Theme.spacingSM) {
                HStack(spacing: Theme.spacingSM) {
                    thumbnailImage(for: artifact, width: 40, height: 56)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(artifact.name)
                            .font(Theme.captionFont)
                            .foregroundColor(Theme.textPrimary)
                            .lineLimit(1)

                        Text("\(artifact.pageCount) pages")
                            .font(Theme.smallFont)
                            .foregroundColor(Theme.textMuted)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .frame(width: 180)
    }
}

struct ArtifactCardView: View {
    let artifact: Artifact

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: Theme.spacingSM) {
                thumbnailImage(for: artifact, width: nil, height: 180)

                Text(artifact.name)
                    .font(Theme.bodyFont)
                    .fontWeight(.medium)
                    .foregroundColor(Theme.textPrimary)
                    .lineLimit(2)

                HStack {
                    Text("\(artifact.pageCount) pages")
                    Text("·")
                    Text(artifact.fileSizeFormatted)
                }
                .font(Theme.smallFont)
                .foregroundColor(Theme.textMuted)

                if !artifact.tagNames.isEmpty {
                    HStack(spacing: Theme.spacingXS) {
                        ForEach(artifact.tagNames.prefix(3), id: \.self) { tag in
                            TagChip(name: tag)
                        }
                    }
                }
            }
        }
    }
}

struct ArtifactListRow: View {
    let artifact: Artifact

    var body: some View {
        HStack(spacing: Theme.spacingMD) {
            thumbnailImage(for: artifact, width: 36, height: 48)

            VStack(alignment: .leading, spacing: 2) {
                Text(artifact.name)
                    .font(Theme.bodyFont)
                    .foregroundColor(Theme.textPrimary)
                Text(artifact.classification)
                    .font(Theme.smallFont)
                    .foregroundColor(Theme.textMuted)
            }

            Spacer()

            Text("\(artifact.pageCount) pages")
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)

            Text(artifact.fileSizeFormatted)
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)

            Text(artifact.dateModified, style: .date)
                .font(Theme.captionFont)
                .foregroundColor(Theme.textMuted)
        }
        .padding(.vertical, Theme.spacingXS)
    }
}

@ViewBuilder
private func thumbnailImage(for artifact: Artifact, width: CGFloat?, height: CGFloat) -> some View {
    if let thumbPath = artifact.thumbnailPath,
       let thumbURL = URL(string: thumbPath),
       let image = NSImage(contentsOf: thumbURL) {
        Image(nsImage: image)
            .resizable()
            .aspectRatio(contentMode: width != nil ? .fill : .fit)
            .frame(width: width, height: height)
            .cornerRadius(4)
    } else {
        RoundedRectangle(cornerRadius: 4)
            .fill(Theme.surfaceLight)
            .frame(width: width ?? 180, height: height)
            .overlay(
                Image(systemName: "doc.fill")
                    .font(width != nil ? .body : .system(size: 32))
                    .foregroundColor(Theme.textMuted)
            )
    }
}
