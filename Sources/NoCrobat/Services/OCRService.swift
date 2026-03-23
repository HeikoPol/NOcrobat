import Foundation
import Vision
import PDFKit
import AppKit

actor OCRService {
    static let shared = OCRService()

    struct OCRResult {
        let text: String
        let pageResults: [PageOCRResult]
    }

    struct PageOCRResult {
        let pageIndex: Int
        let observations: [RecognizedTextBlock]
    }

    struct RecognizedTextBlock {
        let text: String
        let boundingBox: CGRect
        let confidence: Float
    }

    func recognizeText(in document: PDFDocument, progressHandler: @escaping @Sendable (Double) -> Void) async throws -> OCRResult {
        var pageResults: [PageOCRResult] = []
        var allText = ""
        let totalPages = document.pageCount

        for pageIndex in 0..<totalPages {
            guard let page = document.page(at: pageIndex) else { continue }

            let pageRect = page.bounds(for: .mediaBox)
            let scale: CGFloat = 2.0
            let imageSize = CGSize(width: pageRect.width * scale, height: pageRect.height * scale)

            guard let image = renderPageToImage(page: page, size: imageSize),
                  let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                continue
            }

            let observations = try await recognizeTextInImage(cgImage)
            let blocks = observations.map { observation -> RecognizedTextBlock in
                let text = observation.topCandidates(1).first?.string ?? ""
                return RecognizedTextBlock(
                    text: text,
                    boundingBox: observation.boundingBox,
                    confidence: observation.confidence
                )
            }

            let pageText = blocks.map(\.text).joined(separator: "\n")
            allText += pageText + "\n\n"

            pageResults.append(PageOCRResult(pageIndex: pageIndex, observations: blocks))

            let progress = Double(pageIndex + 1) / Double(totalPages)
            progressHandler(progress)
        }

        return OCRResult(text: allText, pageResults: pageResults)
    }

    private func renderPageToImage(page: PDFPage, size: CGSize) -> NSImage? {
        let image = NSImage(size: size)
        image.lockFocus()
        guard let context = NSGraphicsContext.current?.cgContext else {
            image.unlockFocus()
            return nil
        }

        let pageRect = page.bounds(for: .mediaBox)
        let scaleX = size.width / pageRect.width
        let scaleY = size.height / pageRect.height

        context.setFillColor(.white)
        context.fill(CGRect(origin: .zero, size: size))
        context.scaleBy(x: scaleX, y: scaleY)

        page.draw(with: .mediaBox, to: context)
        image.unlockFocus()
        return image
    }

    private func recognizeTextInImage(_ cgImage: CGImage) async throws -> [VNRecognizedTextObservation] {
        try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                continuation.resume(returning: observations)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}
