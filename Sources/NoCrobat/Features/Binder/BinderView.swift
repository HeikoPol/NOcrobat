import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct BinderView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var dataStore: DataStore
    @State private var fileItems: [BinderFileItem] = []
    @State private var isMerging = false
    @State private var mergeError: String?
    @State private var showingError = false

    struct BinderFileItem: Identifiable {
        let id = UUID()
        let url: URL
        let name: String
        let pageCount: Int
        let fileSize: Int64
        var thumbnail: NSImage?
    }

    var totalPages: Int {
        fileItems.reduce(0) { $0 + $1.pageCount }
    }

    var totalSize: Int64 {
        fileItems.reduce(0) { $0 + $1.fileSize }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Binder")
                    .font(Theme.titleFont)
                    .foregroundColor(Theme.textPrimary)

                Spacer()

                if !fileItems.isEmpty {
                    HStack(spacing: Theme.spacingMD) {
                        Text("\(fileItems.count) files")
                        Text("·")
                        Text("\(totalPages) total pages")
                        Text("·")
                        Text(ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file))
                    }
                    .font(Theme.captionFont)
                    .foregroundColor(Theme.textSecondary)
                }

                ActionButton(title: "Add Files", icon: "plus", style: .secondary, action: addFiles)

                ActionButton(title: "Merge All", icon: "doc.on.doc.fill") {
                    mergeFiles()
                }
                .disabled(fileItems.count < 2 || isMerging)
            }
            .padding(Theme.spacingLG)

            Divider().background(Theme.border)

            if fileItems.isEmpty {
                dropZone
            } else {
                fileList
            }
        }
        .background(Theme.background)
        .alert("Merge Error", isPresented: $showingError) {
            Button("OK") {}
        } message: {
            Text(mergeError ?? "Unknown error")
        }
    }

    private var dropZone: some View {
        VStack(spacing: Theme.spacingMD) {
            Image(systemName: "arrow.down.doc")
                .font(.system(size: 48))
                .foregroundColor(Theme.textMuted)

            Text("Drop PDFs here to merge")
                .font(Theme.headlineFont)
                .foregroundColor(Theme.textSecondary)

            Text("Or click Add Files to browse")
                .font(Theme.bodyFont)
                .foregroundColor(Theme.textMuted)

            ActionButton(title: "Add Files", icon: "plus", action: addFiles)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .dropDestination(for: URL.self) { urls, _ in
            let pdfURLs = urls.filter { $0.pathExtension.lowercased() == "pdf" }
            for url in pdfURLs { addFileItem(url: url) }
            return !pdfURLs.isEmpty
        }
    }

    private var fileList: some View {
        VStack(spacing: 0) {
            List {
                ForEach(Array(fileItems.enumerated()), id: \.element.id) { index, item in
                    BinderFileRow(item: item, index: index) {
                        fileItems.removeAll { $0.id == item.id }
                    }
                    .listRowBackground(Theme.surface)
                }
                .onMove { source, destination in
                    fileItems.move(fromOffsets: source, toOffset: destination)
                }
            }
            .listStyle(.plain)

            if isMerging {
                Divider().background(Theme.border)
                HStack {
                    ProgressView().scaleEffect(0.8)
                    Text("Merging PDFs...")
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)
                }
                .padding(Theme.spacingMD)
                .frame(maxWidth: .infinity)
                .background(Theme.surface)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            let pdfURLs = urls.filter { $0.pathExtension.lowercased() == "pdf" }
            for url in pdfURLs { addFileItem(url: url) }
            return !pdfURLs.isEmpty
        }
    }

    private func addFiles() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false

        panel.begin { response in
            guard response == .OK else { return }
            for url in panel.urls { addFileItem(url: url) }
        }
    }

    private func addFileItem(url: URL) {
        guard let doc = PDFDocument(url: url) else { return }
        let attrs = try? Foundation.FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attrs?[.size] as? Int64) ?? 0
        let thumbnail = doc.page(at: 0)?.thumbnail(of: CGSize(width: 40, height: 56), for: .mediaBox)

        fileItems.append(BinderFileItem(
            url: url,
            name: url.deletingPathExtension().lastPathComponent,
            pageCount: doc.pageCount,
            fileSize: size,
            thumbnail: thumbnail
        ))
    }

    private func mergeFiles() {
        isMerging = true
        let urls = fileItems.map(\.url)

        Task {
            do {
                let merged = try await PDFService.shared.merge(urls: urls)
                let outputName = "Merged_\(Date().formatted(.dateTime.year().month().day())).pdf"
                let savedURL = try await PDFService.shared.saveMerged(document: merged, name: outputName)

                let thumbnail = await ThumbnailService.shared.generateThumbnail(for: savedURL)

                await MainActor.run {
                    let artifact = Artifact(
                        name: outputName.replacingOccurrences(of: ".pdf", with: ""),
                        fileURL: savedURL.absoluteString,
                        pageCount: merged.pageCount,
                        fileSize: Int64(merged.dataRepresentation()?.count ?? 0)
                    )
                    dataStore.addArtifact(artifact)
                    isMerging = false
                    fileItems.removeAll()
                    appState.selectedSidebarItem = .library
                }
            } catch {
                await MainActor.run {
                    isMerging = false
                    mergeError = error.localizedDescription
                    showingError = true
                }
            }
        }
    }
}

struct BinderFileRow: View {
    let item: BinderView.BinderFileItem
    let index: Int
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: Theme.spacingMD) {
            Image(systemName: "line.3.horizontal")
                .foregroundColor(Theme.textMuted)
                .font(.system(size: 12))

            Text("\(index + 1)")
                .font(Theme.monoFont)
                .foregroundColor(Theme.textMuted)
                .frame(width: 24)

            if let thumbnail = item.thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 32, height: 44)
                    .cornerRadius(3)
            } else {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Theme.surfaceLight)
                    .frame(width: 32, height: 44)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(Theme.bodyFont)
                    .foregroundColor(Theme.textPrimary)

                Text("\(item.pageCount) pages · \(ByteCountFormatter.string(fromByteCount: item.fileSize, countStyle: .file))")
                    .font(Theme.smallFont)
                    .foregroundColor(Theme.textMuted)
            }

            Spacer()

            Button(action: onRemove) {
                Image(systemName: "xmark.circle")
                    .foregroundColor(Theme.textMuted)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, Theme.spacingXS)
    }
}
