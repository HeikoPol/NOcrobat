import Foundation
import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins

class SignatureProcessingService {
    static let shared = SignatureProcessingService()
    private let context = CIContext()

    func processSignature(image: NSImage, threshold: Float = 0.5) -> NSImage? {
        guard let ciImage = CIImage(data: image.tiffRepresentation ?? Data()) else { return nil }

        // Apply threshold to separate signature from background
        let thresholdFilter = CIFilter.colorThreshold()
        thresholdFilter.inputImage = ciImage
        thresholdFilter.threshold = threshold

        guard let thresholdOutput = thresholdFilter.outputImage else { return nil }

        // Invert to get signature as foreground
        let invertFilter = CIFilter.colorInvert()
        invertFilter.inputImage = thresholdOutput

        guard let invertedOutput = invertFilter.outputImage else { return nil }

        // Use the inverted threshold as alpha mask
        let maskFilter = CIFilter.blendWithMask()
        maskFilter.inputImage = ciImage
        maskFilter.backgroundImage = CIImage(color: .clear).cropped(to: ciImage.extent)
        maskFilter.maskImage = invertedOutput

        guard let finalOutput = maskFilter.outputImage,
              let cgImage = context.createCGImage(finalOutput, from: finalOutput.extent) else {
            return nil
        }

        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    func removeBackground(from image: NSImage) -> NSImage? {
        return processSignature(image: image, threshold: 0.5)
    }

    func exportAsPNG(image: NSImage) -> Data? {
        guard let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData) else {
            return nil
        }
        return bitmap.representation(using: .png, properties: [:])
    }
}
