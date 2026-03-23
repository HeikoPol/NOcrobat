import Foundation
import PDFKit

actor FileManagerService {
    static let shared = FileManagerService()

    private let vaultName = "NoCrobat"

    var vaultURL: URL {
        get throws {
            let appSupport = try Foundation.FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            let vault = appSupport.appendingPathComponent(vaultName)
            if !Foundation.FileManager.default.fileExists(atPath: vault.path) {
                try Foundation.FileManager.default.createDirectory(at: vault, withIntermediateDirectories: true)
            }
            return vault
        }
    }

    func importPDF(from sourceURL: URL) throws -> (url: URL, pageCount: Int, fileSize: Int64) {
        let vault = try vaultURL
        let fileName = uniqueFileName(for: sourceURL.lastPathComponent, in: vault)
        let destinationURL = vault.appendingPathComponent(fileName)

        let accessing = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessing { sourceURL.stopAccessingSecurityScopedResource() } }

        try Foundation.FileManager.default.copyItem(at: sourceURL, to: destinationURL)

        let attrs = try Foundation.FileManager.default.attributesOfItem(atPath: destinationURL.path)
        let fileSize = (attrs[.size] as? Int64) ?? 0

        var pageCount = 0
        if let doc = PDFDocument(url: destinationURL) {
            pageCount = doc.pageCount
        }

        return (destinationURL, pageCount, fileSize)
    }

    func deleteFile(at url: URL) throws {
        if Foundation.FileManager.default.fileExists(atPath: url.path) {
            try Foundation.FileManager.default.removeItem(at: url)
        }
    }

    func exportPDF(from sourceURL: URL, to destinationURL: URL) throws {
        try Foundation.FileManager.default.copyItem(at: sourceURL, to: destinationURL)
    }

    private func uniqueFileName(for name: String, in directory: URL) -> String {
        let fm = Foundation.FileManager.default
        let baseName = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var candidate = name
        var counter = 1
        while fm.fileExists(atPath: directory.appendingPathComponent(candidate).path) {
            candidate = "\(baseName)_\(counter).\(ext)"
            counter += 1
        }
        return candidate
    }
}
