import Foundation
import PDFKit
import AppKit

actor ThumbnailService {
    static let shared = ThumbnailService()

    private var cache: [String: NSImage] = [:]

    func generateThumbnail(for url: URL, pageIndex: Int = 0, size: CGSize = CGSize(width: 200, height: 280)) -> NSImage? {
        let cacheKey = "\(url.absoluteString)_\(pageIndex)"
        if let cached = cache[cacheKey] {
            return cached
        }

        guard let document = PDFDocument(url: url),
              let page = document.page(at: pageIndex) else {
            return nil
        }

        let thumbnail = page.thumbnail(of: size, for: .mediaBox)
        cache[cacheKey] = thumbnail
        return thumbnail
    }

    func generatePageThumbnails(for url: URL, size: CGSize = CGSize(width: 120, height: 170)) -> [NSImage] {
        guard let document = PDFDocument(url: url) else { return [] }

        var thumbnails: [NSImage] = []
        for i in 0..<document.pageCount {
            if let page = document.page(at: i) {
                thumbnails.append(page.thumbnail(of: size, for: .mediaBox))
            }
        }
        return thumbnails
    }

    func invalidateCache(for url: URL) {
        cache = cache.filter { !$0.key.hasPrefix(url.absoluteString) }
    }

    func clearCache() {
        cache.removeAll()
    }
}
