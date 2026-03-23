import SwiftUI
import PDFKit
import AppKit

struct EditorView: View {
    let fileURL: URL
    let artifactName: String
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var dataStore: DataStore
    @State private var pdfDocument: PDFDocument?
    @State private var loadFailed = false
    @State private var currentPage = 1
    @State private var totalPages = 0
    @State private var zoomLevel: CGFloat = 1.0
    @State private var hasUserZoomed = false
    @State private var selectedTool: AnnotationTool = .none
    @State private var showingOCR = false
    @State private var ocrProgress: Double = 0
    @State private var isRunningOCR = false
    @State private var showingProperties = false
    @State private var isDirty = false
    @State private var showSaveError = false
    @State private var showUnsavedAlert = false

    enum AnnotationTool: String, CaseIterable {
        case none = "Cursor"
        case highlight = "Highlight"
        case underline = "Underline"
        case strikethrough = "Strikethrough"
        case signature = "Signature"

        var icon: String {
            switch self {
            case .none: return "cursor.arrow"
            case .highlight: return "highlighter"
            case .underline: return "underline"
            case .strikethrough: return "strikethrough"
            case .signature: return "signature"
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            editorToolbar

            Divider().background(Theme.border)

            HStack(spacing: 0) {
                if loadFailed {
                    VStack(spacing: Theme.spacingMD) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 48))
                            .foregroundColor(Theme.warning)
                        Text("Failed to load PDF")
                            .font(Theme.headlineFont)
                            .foregroundColor(Theme.textPrimary)
                        Text("The file may be corrupted or no longer accessible.")
                            .font(Theme.bodyFont)
                            .foregroundColor(Theme.textSecondary)
                        ActionButton(title: "Back to Library", icon: "arrow.left", style: .secondary) {
                            appState.closeEditor()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let document = pdfDocument {
                    PDFViewWrapper(
                        document: document,
                        selectedTool: $selectedTool,
                        currentPage: $currentPage,
                        zoomLevel: $zoomLevel,
                        hasUserZoomed: $hasUserZoomed,
                        isDirty: $isDirty
                    )
                } else {
                    VStack {
                        ProgressView()
                        Text("Loading PDF...")
                            .foregroundColor(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                if showingProperties {
                    Divider().background(Theme.border)
                    propertiesPanel
                }
            }

            Divider().background(Theme.border)

            bottomBar
        }
        .background(Theme.background)
        .onAppear(perform: loadDocument)
        .sheet(isPresented: $showingOCR) {
            ocrView
        }
        .alert("Save Failed", isPresented: $showSaveError) {
            Button("OK") { }
        } message: {
            Text("The PDF could not be written to disk. The file may be locked or the disk may be full.")
        }
        .alert("Unsaved Changes", isPresented: $showUnsavedAlert) {
            Button("Discard", role: .destructive) {
                isDirty = false
                appState.closeEditor()
            }
            Button("Save & Close") {
                savePDF()
                if !showSaveError {
                    appState.closeEditor()
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("You have unsaved changes. What would you like to do?")
        }
    }

    private var editorToolbar: some View {
        HStack(spacing: Theme.spacingSM) {
            // Back button
            Button(action: {
                if isDirty {
                    showUnsavedAlert = true
                } else {
                    appState.closeEditor()
                }
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                    Text("Library")
                }
                .foregroundColor(Theme.accent)
            }
            .buttonStyle(.plain)

            Divider().frame(height: 20)

            Text(artifactName)
                .font(Theme.headlineFont)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(1)

            Divider().frame(height: 20)

            // Annotation tools
            ForEach(AnnotationTool.allCases, id: \.rawValue) { tool in
                Button(action: { selectedTool = tool }) {
                    Image(systemName: tool.icon)
                        .foregroundColor(selectedTool == tool ? Theme.accent : Theme.textSecondary)
                        .padding(6)
                        .background(selectedTool == tool ? Theme.accentMuted : Color.clear)
                        .cornerRadius(Theme.cornerRadiusSM)
                }
                .buttonStyle(.plain)
                .help(tool.rawValue)
            }

            Spacer()

            // Organize — navigates inline, not a modal
            ActionButton(title: "Organize", icon: "rectangle.grid.2x2", style: .secondary) {
                appState.openOrganizer(url: fileURL, name: artifactName)
            }
            .disabled(pdfDocument == nil)

            ActionButton(title: "OCR", icon: "doc.text.viewfinder", style: .secondary) {
                showingOCR = true
            }
            .disabled(pdfDocument == nil)

            Button(action: { showingProperties.toggle() }) {
                Image(systemName: "sidebar.right")
                    .foregroundColor(showingProperties ? Theme.accent : Theme.textSecondary)
            }
            .buttonStyle(.plain)

            ActionButton(title: "Save", icon: "square.and.arrow.down", style: isDirty ? .primary : .secondary) {
                savePDF()
            }
            .disabled(!isDirty)

            ActionButton(title: "Export", icon: "square.and.arrow.up", style: .secondary) {
                exportPDF()
            }
            .disabled(pdfDocument == nil)
        }
        .padding(.horizontal, Theme.spacingMD)
        .padding(.vertical, Theme.spacingSM)
        .background(Theme.surface)
    }

    private var bottomBar: some View {
        HStack {
            HStack(spacing: Theme.spacingSM) {
                Button(action: previousPage) {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.plain)
                .disabled(currentPage <= 1)

                Text("Page \(currentPage) of \(totalPages)")
                    .font(Theme.captionFont)
                    .foregroundColor(Theme.textSecondary)

                Button(action: nextPage) {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.plain)
                .disabled(currentPage >= totalPages)
            }

            Spacer()

            HStack(spacing: Theme.spacingSM) {
                Button(action: zoomOut) {
                    Image(systemName: "minus.magnifyingglass")
                }
                .buttonStyle(.plain)

                Text("\(Int(zoomLevel * 100))%")
                    .font(Theme.captionFont)
                    .foregroundColor(Theme.textSecondary)
                    .frame(width: 45)

                Button(action: zoomIn) {
                    Image(systemName: "plus.magnifyingglass")
                }
                .buttonStyle(.plain)

                Button(action: zoomFit) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Theme.spacingMD)
        .padding(.vertical, Theme.spacingSM)
        .background(Theme.surface)
        .foregroundColor(Theme.textSecondary)
    }

    private var propertiesPanel: some View {
        VStack(alignment: .leading, spacing: Theme.spacingMD) {
            Text("Properties")
                .font(Theme.headlineFont)
                .foregroundColor(Theme.textPrimary)

            if let document = pdfDocument, let page = document.page(at: currentPage - 1) {
                let bounds = page.bounds(for: .mediaBox)

                Group {
                    propertyRow("Pages", "\(totalPages)")
                    propertyRow("Current Page", "\(currentPage)")
                    propertyRow("Page Size", String(format: "%.0f x %.0f pt", bounds.width, bounds.height))
                    propertyRow("Orientation", bounds.width > bounds.height ? "Landscape" : "Portrait")

                    if let attrs = document.documentAttributes {
                        if let title = attrs[PDFDocumentAttribute.titleAttribute] as? String, !title.isEmpty {
                            propertyRow("Title", title)
                        }
                        if let author = attrs[PDFDocumentAttribute.authorAttribute] as? String, !author.isEmpty {
                            propertyRow("Author", author)
                        }
                    }
                }
            }

            Spacer()
        }
        .padding(Theme.spacingMD)
        .frame(width: 250)
        .background(Theme.surface)
    }

    private func propertyRow(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(Theme.smallFont)
                .foregroundColor(Theme.textMuted)
            Text(value)
                .font(Theme.bodyFont)
                .foregroundColor(Theme.textPrimary)
        }
    }

    private var ocrView: some View {
        VStack(spacing: Theme.spacingLG) {
            Text("OCR Text Recognition")
                .font(Theme.headlineFont)
                .foregroundColor(Theme.textPrimary)

            if isRunningOCR {
                VStack(spacing: Theme.spacingMD) {
                    ProgressView(value: ocrProgress)
                        .tint(Theme.accent)
                    Text("Scanning page \(Int(ocrProgress * Double(totalPages))) of \(totalPages)...")
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)
                }
            } else {
                Text("Scan this document with OCR to make text selectable and searchable.")
                    .font(Theme.bodyFont)
                    .foregroundColor(Theme.textSecondary)
                    .multilineTextAlignment(.center)

                HStack {
                    ActionButton(title: "Cancel", style: .secondary) {
                        showingOCR = false
                    }
                    ActionButton(title: "Start Scan", icon: "doc.text.viewfinder") {
                        runOCR()
                    }
                }
            }
        }
        .padding(Theme.spacingXL)
        .frame(width: 400)
        .background(Theme.surface)
    }

    private func loadDocument() {
        if let doc = PDFDocument(url: fileURL) {
            pdfDocument = doc
            totalPages = doc.pageCount
        } else {
            loadFailed = true
        }
    }

    private func previousPage() {
        if currentPage > 1 { currentPage -= 1 }
    }

    private func nextPage() {
        if currentPage < totalPages { currentPage += 1 }
    }

    private func zoomIn() {
        zoomLevel = min(zoomLevel + 0.25, 5.0)
        hasUserZoomed = true
    }

    private func zoomOut() {
        zoomLevel = max(zoomLevel - 0.25, 0.25)
        hasUserZoomed = true
    }

    private func zoomFit() {
        hasUserZoomed = false
        zoomLevel = 1.0
    }

    private func savePDF() {
        guard let doc = pdfDocument else { return }

        // Flatten all annotations into page content so markups become permanent
        let flattened = flattenAnnotations(in: doc)

        let success = flattened.write(to: fileURL)
        if success {
            // Reload the flattened document so the view reflects the saved state
            if let reloaded = PDFDocument(url: fileURL) {
                pdfDocument = reloaded
                totalPages = reloaded.pageCount
            }
            isDirty = false
            updateArtifactMetadata(doc: flattened)
            regenerateThumbnail()
        } else {
            showSaveError = true
        }
    }

    /// Renders each page (content + annotations) into a new PDF page,
    /// baking annotations permanently into the page content stream.
    private func flattenAnnotations(in document: PDFDocument) -> PDFDocument {
        let newDoc = PDFDocument()

        for i in 0..<document.pageCount {
            guard let page = document.page(at: i) else { continue }
            let mediaBox = page.bounds(for: .mediaBox)

            let data = NSMutableData()
            guard let consumer = CGDataConsumer(data: data as CFMutableData) else { continue }

            var box = mediaBox
            guard let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { continue }

            context.beginPDFPage(nil)

            // Draw original page content + all annotations into the PDF context
            page.draw(with: .mediaBox, to: context)

            context.endPDFPage()
            context.closePDF()

            if let rendered = PDFDocument(data: data as Data), let newPage = rendered.page(at: 0) {
                newDoc.insert(newPage, at: i)
            }
        }

        // Preserve document attributes (title, author, etc.)
        if let attrs = document.documentAttributes {
            newDoc.documentAttributes = attrs
        }

        return newDoc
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
            // Clear cached thumbnail so it's re-generated from the updated file
            await ThumbnailService.shared.invalidateCache(for: fileURL)
            let thumbnail = await ThumbnailService.shared.generateThumbnail(for: fileURL)

            guard let artifact = dataStore.artifacts.first(where: { $0.fileURL == fileURL.absoluteString }),
                  let thumbnail else { return }

            // Overwrite the thumbnail file on disk
            if let existingPath = artifact.thumbnailPath,
               let existingURL = URL(string: existingPath) {
                try? thumbnail.tiffRepresentation?.write(to: existingURL)
            } else {
                // No thumbnail file yet — create one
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

    private func exportPDF() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = artifactName + ".pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        pdfDocument?.write(to: url)
    }

    private func runOCR() {
        guard let document = pdfDocument else { return }
        isRunningOCR = true

        Task {
            do {
                let _ = try await OCRService.shared.recognizeText(in: document) { progress in
                    Task { @MainActor in
                        ocrProgress = progress
                    }
                }
                await MainActor.run {
                    isRunningOCR = false
                    showingOCR = false
                }
            } catch {
                await MainActor.run {
                    isRunningOCR = false
                }
                print("OCR failed: \(error)")
            }
        }
    }
}

// MARK: - Annotatable PDFView Subclass

class AnnotatablePDFView: PDFView {
    var activeTool: EditorView.AnnotationTool = .none
    var onAnnotationAdded: (() -> Void)?
    var onAnnotationRemoved: (() -> Void)?
    let annotationUndoManager = UndoManager()

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "z" {
            if event.modifierFlags.contains(.shift) {
                redo()
            } else {
                undo()
            }
            return
        }
        super.keyDown(with: event)
    }

    func undo() {
        guard annotationUndoManager.canUndo else { return }
        annotationUndoManager.undo()
        onAnnotationRemoved?()
    }

    func redo() {
        guard annotationUndoManager.canRedo else { return }
        annotationUndoManager.redo()
        onAnnotationAdded?()
    }

    private func registerUndo(add annotation: PDFAnnotation, to page: PDFPage) {
        annotationUndoManager.registerUndo(withTarget: self) { target in
            page.removeAnnotation(annotation)
            target.registerRedo(add: annotation, to: page)
        }
    }

    private func registerRedo(add annotation: PDFAnnotation, to page: PDFPage) {
        annotationUndoManager.registerUndo(withTarget: self) { target in
            page.addAnnotation(annotation)
            target.registerUndo(add: annotation, to: page)
        }
    }

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)

        guard let selection = currentSelection,
              !selection.string.isNilOrEmpty else { return }

        switch activeTool {
        case .highlight:
            addMarkupAnnotation(selection: selection, type: .highlight)
        case .underline:
            addMarkupAnnotation(selection: selection, type: .underline)
        case .strikethrough:
            addMarkupAnnotation(selection: selection, type: .strikeOut)
        default:
            break
        }
    }

    private func addMarkupAnnotation(selection: PDFSelection, type: PDFMarkupType) {
        let lines = selection.selectionsByLine()
        for line in lines {
            guard let page = line.pages.first else { continue }
            let bounds = line.bounds(for: page)
            guard bounds.width > 0, bounds.height > 0 else { continue }

            let annotationType: PDFAnnotationSubtype
            switch type {
            case .highlight: annotationType = .highlight
            case .underline: annotationType = .underline
            case .strikeOut: annotationType = .strikeOut
            @unknown default: annotationType = .highlight
            }

            let annotation = PDFAnnotation(bounds: bounds, forType: annotationType, withProperties: nil)

            // Set quadrilateral points — required for underline/strikethrough to render
            let topLeft = NSValue(point: NSPoint(x: bounds.minX, y: bounds.maxY))
            let topRight = NSValue(point: NSPoint(x: bounds.maxX, y: bounds.maxY))
            let bottomLeft = NSValue(point: NSPoint(x: bounds.minX, y: bounds.minY))
            let bottomRight = NSValue(point: NSPoint(x: bounds.maxX, y: bounds.minY))
            annotation.setValue([topLeft, topRight, bottomLeft, bottomRight], forAnnotationKey: .quadPoints)

            switch type {
            case .highlight:
                annotation.color = NSColor.yellow.withAlphaComponent(0.3)
            case .underline:
                annotation.color = NSColor.blue
            case .strikeOut:
                annotation.color = NSColor.red
            @unknown default:
                annotation.color = NSColor.yellow.withAlphaComponent(0.3)
            }

            page.addAnnotation(annotation)
            registerUndo(add: annotation, to: page)
        }
        clearSelection()
        onAnnotationAdded?()
    }
}

// MARK: - String helper

private extension Optional where Wrapped == String {
    var isNilOrEmpty: Bool {
        switch self {
        case .none: return true
        case .some(let value): return value.isEmpty
        }
    }
}

// MARK: - PDFView Wrapper

struct PDFViewWrapper: NSViewRepresentable {
    let document: PDFDocument
    @Binding var selectedTool: EditorView.AnnotationTool
    @Binding var currentPage: Int
    @Binding var zoomLevel: CGFloat
    @Binding var hasUserZoomed: Bool
    @Binding var isDirty: Bool

    func makeNSView(context: Context) -> AnnotatablePDFView {
        let pdfView = AnnotatablePDFView()
        pdfView.document = document
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.backgroundColor = NSColor(Theme.background)

        pdfView.onAnnotationAdded = {
            DispatchQueue.main.async {
                self.isDirty = true
            }
        }

        pdfView.onAnnotationRemoved = {
            DispatchQueue.main.async {
                self.isDirty = true
            }
        }

        NotificationCenter.default.addObserver(
            context.coordinator,
            selector: #selector(Coordinator.pageChanged(_:)),
            name: .PDFViewPageChanged,
            object: pdfView
        )

        return pdfView
    }

    func updateNSView(_ pdfView: AnnotatablePDFView, context: Context) {
        if pdfView.document !== document {
            pdfView.document = document
            pdfView.autoScales = true
        }

        // Sync annotation tool
        pdfView.activeTool = selectedTool

        pdfView.onAnnotationAdded = {
            DispatchQueue.main.async {
                self.isDirty = true
            }
        }

        if hasUserZoomed {
            if pdfView.autoScales {
                pdfView.autoScales = false
            }
            pdfView.scaleFactor = zoomLevel
        } else if !pdfView.autoScales {
            pdfView.autoScales = true
        }

        if let page = document.page(at: currentPage - 1),
           pdfView.currentPage !== page {
            pdfView.go(to: page)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject {
        var parent: PDFViewWrapper

        init(_ parent: PDFViewWrapper) {
            self.parent = parent
        }

        @objc func pageChanged(_ notification: Notification) {
            guard let pdfView = notification.object as? PDFView,
                  let currentPage = pdfView.currentPage,
                  let document = pdfView.document else {
                return
            }
            let pageIndex = document.index(for: currentPage)
            DispatchQueue.main.async {
                self.parent.currentPage = pageIndex + 1
            }
        }
    }
}
