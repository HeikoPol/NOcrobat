import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct OrganizerView: View {
    let fileURL: URL
    let artifactName: String
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var dataStore: DataStore
    @State private var document: PDFDocument?
    @State private var pageThumbnails: [PageItem] = []
    @State private var selectedPages: Set<Int> = []
    @State private var isDirty = false
    @State private var draggingIndex: Int?
    @State private var showSaveError = false

    struct PageItem: Identifiable, Equatable {
        let id: UUID = UUID()
        var pageIndex: Int
        var image: NSImage
        var rotation: Int

        static func == (lhs: PageItem, rhs: PageItem) -> Bool {
            lhs.id == rhs.id
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider().background(Theme.border)
            pageGrid
        }
        .background(Theme.background)
        .onAppear(perform: loadPages)
        .alert("Save Failed", isPresented: $showSaveError) {
            Button("OK") { }
        } message: {
            Text("The PDF could not be written to disk. The file may be locked or the disk may be full.")
        }
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack(spacing: Theme.spacingSM) {
            // Back to editor
            Button(action: { appState.navigateBack() }) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                    Text("Editor")
                }
                .foregroundColor(Theme.accent)
            }
            .buttonStyle(.plain)

            Divider().frame(height: 20)

            Text("Page Organizer")
                .font(Theme.headlineFont)
                .foregroundColor(Theme.textPrimary)

            Text("\(pageThumbnails.count) pages")
                .font(Theme.captionFont)
                .foregroundColor(Theme.textSecondary)

            if !selectedPages.isEmpty {
                TagChip(name: "\(selectedPages.count) selected", color: Theme.accent)
            }

            Spacer()

            // Page action icons — compact, no text wrapping
            Group {
                iconButton("rotate.right", help: "Rotate 90°", action: rotateSelected)
                iconButton("doc.on.doc", help: "Duplicate", action: duplicateSelected)
                iconButton("arrow.up.doc", help: "Extract", action: extractSelected)
                iconButton("trash", help: "Delete", color: Theme.error, action: deleteSelected)
            }
            .disabled(selectedPages.isEmpty)

            Divider().frame(height: 20)

            ActionButton(title: "Save", icon: "checkmark") { save() }
                .disabled(!isDirty)
        }
        .padding(.horizontal, Theme.spacingMD)
        .padding(.vertical, Theme.spacingSM)
        .background(Theme.surface)
    }

    private func iconButton(_ systemName: String, help: String, color: Color = Theme.textSecondary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14))
                .foregroundColor(selectedPages.isEmpty ? Theme.textMuted : color)
                .frame(width: 32, height: 28)
                .background(Theme.surfaceLight)
                .cornerRadius(Theme.cornerRadiusSM)
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - Page Grid with Drag & Drop

    private var pageGrid: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 140, maximum: 160), spacing: Theme.spacingMD)],
                spacing: Theme.spacingMD
            ) {
                ForEach(Array(pageThumbnails.enumerated()), id: \.element.id) { index, page in
                    PageThumbnailView(
                        page: page,
                        index: index,
                        isSelected: selectedPages.contains(index),
                        isDragTarget: draggingIndex != nil && draggingIndex != index
                    )
                    .onTapGesture {
                        toggleSelection(index)
                    }
                    .onDrag {
                        draggingIndex = index
                        return NSItemProvider(object: "\(index)" as NSString)
                    }
                    .onDrop(
                        of: [.text],
                        delegate: PageDropDelegate(
                            targetIndex: index,
                            draggingIndex: $draggingIndex,
                            pages: $pageThumbnails,
                            selectedPages: $selectedPages,
                            document: document,
                            onReorder: { isDirty = true }
                        )
                    )
                }
            }
            .padding(Theme.spacingLG)
            .animation(.default, value: pageThumbnails.map(\.id))
        }
    }

    // MARK: - Data

    private func loadPages() {
        guard let doc = PDFDocument(url: fileURL) else { return }
        document = doc
        rebuildThumbnails(from: doc)
    }

    private func rebuildThumbnails(from doc: PDFDocument) {
        var items: [PageItem] = []
        for i in 0..<doc.pageCount {
            if let page = doc.page(at: i) {
                let thumbnail = page.thumbnail(of: CGSize(width: 140, height: 190), for: .mediaBox)
                items.append(PageItem(pageIndex: i, image: thumbnail, rotation: page.rotation))
            }
        }
        pageThumbnails = items
    }

    // MARK: - Selection

    private func toggleSelection(_ index: Int) {
        if NSEvent.modifierFlags.contains(.command) {
            if selectedPages.contains(index) {
                selectedPages.remove(index)
            } else {
                selectedPages.insert(index)
            }
        } else if NSEvent.modifierFlags.contains(.shift), let last = selectedPages.max() {
            let range = min(last, index)...max(last, index)
            selectedPages.formUnion(range)
        } else {
            selectedPages = [index]
        }
    }

    // MARK: - Page Actions

    private func rotateSelected() {
        guard let doc = document else { return }
        for index in selectedPages.sorted() where index < doc.pageCount {
            if let page = doc.page(at: index) {
                page.rotation += 90
            }
        }
        isDirty = true
        rebuildThumbnails(from: doc)
    }

    private func duplicateSelected() {
        guard let doc = document else { return }
        // Insert duplicates after each selected page (iterate in reverse to keep indices stable)
        for index in selectedPages.sorted(by: >) where index < doc.pageCount {
            if let page = doc.page(at: index), let copy = page.copy() as? PDFPage {
                doc.insert(copy, at: index + 1)
            }
        }
        isDirty = true
        selectedPages.removeAll()
        rebuildThumbnails(from: doc)
    }

    private func extractSelected() {
        guard let doc = document else { return }
        let indices = selectedPages.sorted()
        let extracted = PDFDocument()
        for (newIdx, srcIdx) in indices.enumerated() {
            if let page = doc.page(at: srcIdx) {
                extracted.insert(page, at: newIdx)
            }
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "extracted_pages.pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        extracted.write(to: url)
    }

    private func deleteSelected() {
        guard let doc = document else { return }
        for index in selectedPages.sorted(by: >) {
            doc.removePage(at: index)
        }
        isDirty = true
        selectedPages.removeAll()
        rebuildThumbnails(from: doc)
    }

    private func save() {
        guard let doc = document else { return }
        let success = doc.write(to: fileURL)
        if success {
            isDirty = false
            updateArtifactMetadata(doc: doc)
            regenerateThumbnail()
        } else {
            showSaveError = true
        }
    }

    private func updateArtifactMetadata(doc: PDFDocument) {
        guard let artifact = dataStore.artifacts.first(where: { $0.fileURL == fileURL.absoluteString }) else { return }
        artifact.dateModified = Date()
        artifact.pageCount = doc.pageCount
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
           let size = attrs[.size] as? Int64 {
            artifact.fileSize = size
        }
        dataStore.updateArtifact(artifact)
    }

    private func regenerateThumbnail() {
        Task {
            await ThumbnailService.shared.invalidateCache(for: fileURL)
            let thumbnail = await ThumbnailService.shared.generateThumbnail(for: fileURL)

            guard let artifact = dataStore.artifacts.first(where: { $0.fileURL == fileURL.absoluteString }),
                  let thumbnail else { return }

            if let existingPath = artifact.thumbnailPath,
               let existingURL = URL(string: existingPath) {
                try? thumbnail.tiffRepresentation?.write(to: existingURL)
            } else {
                let vault = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
                    .appendingPathComponent("NoCrobat/thumbnails")
                try? FileManager.default.createDirectory(at: vault, withIntermediateDirectories: true)
                let thumbFile = vault.appendingPathComponent(UUID().uuidString + ".tiff")
                if let data = thumbnail.tiffRepresentation {
                    try? data.write(to: thumbFile)
                    artifact.thumbnailPath = thumbFile.absoluteString
                    dataStore.updateArtifact(artifact)
                }
            }
        }
    }
}

// MARK: - Drop Delegate

struct PageDropDelegate: DropDelegate {
    let targetIndex: Int
    @Binding var draggingIndex: Int?
    @Binding var pages: [OrganizerView.PageItem]
    @Binding var selectedPages: Set<Int>
    let document: PDFDocument?
    let onReorder: () -> Void

    func dropEntered(info: DropInfo) {
        guard let source = draggingIndex, source != targetIndex, let doc = document else { return }

        // Move the page in the actual PDFDocument
        if let page = doc.page(at: source), let copy = page.copy() as? PDFPage {
            doc.removePage(at: source)
            let dest = targetIndex > source ? targetIndex - 1 : targetIndex
            doc.insert(copy, at: dest)
        }

        withAnimation(.easeInOut(duration: 0.2)) {
            pages.move(fromOffsets: IndexSet(integer: source), toOffset: targetIndex > source ? targetIndex + 1 : targetIndex)
            // Keep pageIndex in sync with actual document position
            for i in pages.indices {
                pages[i].pageIndex = i
            }
        }

        draggingIndex = targetIndex
        selectedPages.removeAll()
        onReorder()
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingIndex = nil
        return true
    }
}

// MARK: - Page Thumbnail

struct PageThumbnailView: View {
    let page: OrganizerView.PageItem
    let index: Int
    let isSelected: Bool
    var isDragTarget: Bool = false

    var body: some View {
        VStack(spacing: Theme.spacingXS) {
            Image(nsImage: page.image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 170)
                .cornerRadius(Theme.cornerRadiusSM)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cornerRadiusSM)
                        .stroke(isSelected ? Theme.accent : Theme.border, lineWidth: isSelected ? 2 : 1)
                )
                .shadow(color: isSelected ? Theme.accent.opacity(0.3) : .clear, radius: 8)

            Text("\(index + 1)")
                .font(Theme.captionFont)
                .foregroundColor(isSelected ? Theme.accent : Theme.textSecondary)
        }
        .padding(Theme.spacingSM)
        .background(isSelected ? Theme.accentMuted : Color.clear)
        .cornerRadius(Theme.cornerRadius)
        .opacity(isDragTarget ? 0.95 : 1.0)
    }
}
