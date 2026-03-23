import Foundation
import PDFKit

actor PDFService {
    static let shared = PDFService()

    func merge(urls: [URL]) throws -> PDFDocument {
        let merged = PDFDocument()
        var pageIndex = 0
        for url in urls {
            guard let doc = PDFDocument(url: url) else {
                throw PDFServiceError.cannotOpenFile(url.lastPathComponent)
            }
            for i in 0..<doc.pageCount {
                if let page = doc.page(at: i) {
                    merged.insert(page, at: pageIndex)
                    pageIndex += 1
                }
            }
        }
        return merged
    }

    func saveMerged(document: PDFDocument, name: String) async throws -> URL {
        let vault = try await FileManagerService.shared.vaultURL
        let url = vault.appendingPathComponent(name)
        guard document.write(to: url) else {
            throw PDFServiceError.writeFailed
        }
        return url
    }

    func extractPages(from url: URL, pageIndices: [Int]) -> PDFDocument? {
        guard let source = PDFDocument(url: url) else { return nil }
        let extracted = PDFDocument()
        for (newIndex, sourceIndex) in pageIndices.enumerated() {
            if let page = source.page(at: sourceIndex) {
                extracted.insert(page, at: newIndex)
            }
        }
        return extracted
    }

    func deletePage(from document: PDFDocument, at index: Int) {
        guard index >= 0, index < document.pageCount else { return }
        document.removePage(at: index)
    }

    func rotatePage(in document: PDFDocument, at index: Int, by degrees: Int) {
        guard let page = document.page(at: index) else { return }
        page.rotation += degrees
    }

    func duplicatePage(in document: PDFDocument, at index: Int) {
        guard let page = document.page(at: index) else { return }
        let copy = page.copy() as! PDFPage
        document.insert(copy, at: index + 1)
    }

    func movePage(in document: PDFDocument, from sourceIndex: Int, to destinationIndex: Int) {
        guard let page = document.page(at: sourceIndex) else { return }
        let copy = page.copy() as! PDFPage
        document.removePage(at: sourceIndex)
        let adjustedDestination = destinationIndex > sourceIndex ? destinationIndex - 1 : destinationIndex
        document.insert(copy, at: adjustedDestination)
    }

    func addTextAnnotation(to page: PDFPage, text: String, at point: CGPoint, fontSize: CGFloat = 14) {
        let bounds = CGRect(x: point.x, y: point.y, width: 200, height: fontSize + 10)
        let annotation = PDFAnnotation(bounds: bounds, forType: .freeText, withProperties: nil)
        annotation.contents = text
        annotation.font = NSFont.systemFont(ofSize: fontSize)
        annotation.color = .clear
        annotation.fontColor = .black
        page.addAnnotation(annotation)
    }

    func addHighlight(to page: PDFPage, bounds: CGRect, color: NSColor = .yellow) {
        let annotation = PDFAnnotation(bounds: bounds, forType: .highlight, withProperties: nil)
        annotation.color = color.withAlphaComponent(0.3)
        page.addAnnotation(annotation)
    }

    func addStampAnnotation(to page: PDFPage, image: NSImage, at bounds: CGRect) {
        let annotation = PDFAnnotation(bounds: bounds, forType: .stamp, withProperties: nil)
        let border = PDFBorder()
        border.lineWidth = 0
        annotation.border = border

        // Create an appearance stream by rendering the image into a PDF page context
        if let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            let stampImage = NSImage(cgImage: cgImage, size: bounds.size)
            annotation.setValue(stampImage, forAnnotationKey: PDFAnnotationKey(rawValue: "/AP"))
        }

        page.addAnnotation(annotation)
    }

    func flattenAnnotations(in document: PDFDocument) -> Data? {
        return document.dataRepresentation()
    }
}

enum PDFServiceError: LocalizedError {
    case cannotOpenFile(String)
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .cannotOpenFile(let name): return "Cannot open file: \(name)"
        case .writeFailed: return "Failed to write PDF file"
        }
    }
}
