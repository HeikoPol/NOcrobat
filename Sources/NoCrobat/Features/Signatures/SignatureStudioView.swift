import SwiftUI
import AppKit
import PDFKit

struct SignatureStudioView: View {
    @EnvironmentObject var appState: AppState
    @State private var signatureImage: NSImage?
    @State private var processedImage: NSImage?
    @State private var threshold: Float = 0.5
    @State private var canvasLines: [[CGPoint]] = []
    @State private var currentLine: [CGPoint] = []
    @State private var strokeColor: Color = .white
    @State private var strokeWidth: CGFloat = 3.0
    @State private var showingExportOptions = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Signature Studio")
                    .font(Theme.titleFont)
                    .foregroundColor(Theme.textPrimary)

                Spacer()

                ActionButton(title: "Clear", icon: "trash", style: .secondary) {
                    clearCanvas()
                }

                ActionButton(title: "Import Image", icon: "photo", style: .secondary) {
                    importSignatureImage()
                }

                ActionButton(title: "Export", icon: "square.and.arrow.up") {
                    showingExportOptions = true
                }
                .disabled(signatureImage == nil && canvasLines.isEmpty)
            }
            .padding(Theme.spacingLG)

            Divider().background(Theme.border)

            HStack(spacing: 0) {
                // Canvas area
                VStack(spacing: Theme.spacingMD) {
                    Text("Draw your signature below")
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)

                    SignatureCanvasView(
                        lines: $canvasLines,
                        currentLine: $currentLine,
                        strokeColor: $strokeColor,
                        strokeWidth: $strokeWidth,
                        onFinishDrawing: { captureCanvas() }
                    )
                    .frame(height: 250)
                    .background(Theme.surface)
                    .cornerRadius(Theme.cornerRadiusLG)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.cornerRadiusLG)
                            .stroke(Theme.border, lineWidth: 1)
                    )

                    // Drawing tools
                    HStack(spacing: Theme.spacingMD) {
                        HStack(spacing: Theme.spacingSM) {
                            Text("Stroke")
                                .font(Theme.captionFont)
                                .foregroundColor(Theme.textMuted)

                            Slider(value: $strokeWidth, in: 1...10, step: 0.5)
                                .frame(width: 120)
                                .tint(Theme.accent)

                            Text(String(format: "%.1f", strokeWidth))
                                .font(Theme.monoFont)
                                .foregroundColor(Theme.textSecondary)
                                .frame(width: 30)
                        }

                        Divider().frame(height: 20)

                        HStack(spacing: Theme.spacingSM) {
                            Text("Color")
                                .font(Theme.captionFont)
                                .foregroundColor(Theme.textMuted)

                            ForEach([Color.white, Color.black, Color.blue, Color(hex: 0x4F46E5)], id: \.self) { color in
                                Circle()
                                    .fill(color)
                                    .frame(width: 20, height: 20)
                                    .overlay(
                                        Circle()
                                            .stroke(strokeColor == color ? Theme.accent : Theme.border, lineWidth: 2)
                                    )
                                    .onTapGesture { strokeColor = color }
                            }
                        }
                    }
                }
                .padding(Theme.spacingLG)
                .frame(maxWidth: .infinity)

                Divider().background(Theme.border)

                // Processing panel
                VStack(alignment: .leading, spacing: Theme.spacingMD) {
                    Text("Processing")
                        .font(Theme.headlineFont)
                        .foregroundColor(Theme.textPrimary)

                    // Threshold control
                    VStack(alignment: .leading, spacing: Theme.spacingSM) {
                        Text("Threshold")
                            .font(Theme.captionFont)
                            .foregroundColor(Theme.textMuted)

                        HStack {
                            Slider(value: $threshold, in: 0...1, step: 0.05)
                                .tint(Theme.accent)
                                .onChange(of: threshold) { _, _ in
                                    processCurrentSignature()
                                }

                            Text(String(format: "%.0f%%", threshold * 100))
                                .font(Theme.monoFont)
                                .foregroundColor(Theme.textSecondary)
                                .frame(width: 40)
                        }
                    }

                    // Preview
                    VStack(alignment: .leading, spacing: Theme.spacingSM) {
                        Text("Preview")
                            .font(Theme.captionFont)
                            .foregroundColor(Theme.textMuted)

                        if let processed = processedImage {
                            Image(nsImage: processed)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxHeight: 150)
                                .background(
                                    // Checkerboard to show transparency
                                    CheckerboardView()
                                )
                                .cornerRadius(Theme.cornerRadius)
                        } else if let original = signatureImage {
                            Image(nsImage: original)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxHeight: 150)
                                .cornerRadius(Theme.cornerRadius)
                        } else {
                            RoundedRectangle(cornerRadius: Theme.cornerRadius)
                                .fill(Theme.surfaceLight)
                                .frame(height: 150)
                                .overlay(
                                    Text("No signature yet")
                                        .font(Theme.captionFont)
                                        .foregroundColor(Theme.textMuted)
                                )
                        }
                    }

                    Spacer()

                    // Export options
                    VStack(spacing: Theme.spacingSM) {
                        ActionButton(title: "Export PNG", icon: "photo", style: .secondary) {
                            exportAsPNG()
                        }
                        .disabled(processedImage == nil && signatureImage == nil)
                    }
                }
                .padding(Theme.spacingLG)
                .frame(width: 300)
                .background(Theme.surface)
            }
        }
        .background(Theme.background)
    }

    private func captureCanvas() {
        let size = CGSize(width: 600, height: 250)
        let image = NSImage(size: size)
        image.lockFocus()

        let context = NSGraphicsContext.current!.cgContext
        context.setFillColor(NSColor.white.cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        let nsColor = NSColor(strokeColor)
        context.setStrokeColor(nsColor.cgColor)
        context.setLineWidth(strokeWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)

        for line in canvasLines {
            guard let first = line.first else { continue }
            context.move(to: CGPoint(x: first.x, y: size.height - first.y))
            for point in line.dropFirst() {
                context.addLine(to: CGPoint(x: point.x, y: size.height - point.y))
            }
            context.strokePath()
        }

        image.unlockFocus()
        signatureImage = image
        processCurrentSignature()
    }

    private func processCurrentSignature() {
        guard let image = signatureImage else { return }
        processedImage = SignatureProcessingService.shared.processSignature(image: image, threshold: threshold)
    }

    private func clearCanvas() {
        canvasLines.removeAll()
        currentLine.removeAll()
        signatureImage = nil
        processedImage = nil
    }

    private func importSignatureImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff]
        panel.allowsMultipleSelection = false

        panel.begin { response in
            guard response == .OK, let url = panel.url,
                  let image = NSImage(contentsOf: url) else { return }
            signatureImage = image
            processCurrentSignature()
        }
    }

    private func exportAsPNG() {
        let imageToExport = processedImage ?? signatureImage
        guard let image = imageToExport,
              let data = SignatureProcessingService.shared.exportAsPNG(image: image) else { return }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "signature.png"

        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            try? data.write(to: url)
        }
    }
}

// MARK: - Signature Canvas

struct SignatureCanvasView: NSViewRepresentable {
    @Binding var lines: [[CGPoint]]
    @Binding var currentLine: [CGPoint]
    @Binding var strokeColor: Color
    @Binding var strokeWidth: CGFloat
    var onFinishDrawing: () -> Void

    func makeNSView(context: Context) -> SignatureNSView {
        let view = SignatureNSView()
        view.delegate = context.coordinator
        return view
    }

    func updateNSView(_ nsView: SignatureNSView, context: Context) {
        nsView.lines = lines
        nsView.currentLine = currentLine
        nsView.strokeColor = NSColor(strokeColor)
        nsView.strokeWidth = strokeWidth
        nsView.needsDisplay = true
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, SignatureNSViewDelegate {
        var parent: SignatureCanvasView

        init(_ parent: SignatureCanvasView) {
            self.parent = parent
        }

        func didAddPoint(_ point: CGPoint) {
            parent.currentLine.append(point)
        }

        func didFinishLine() {
            if !parent.currentLine.isEmpty {
                parent.lines.append(parent.currentLine)
                parent.currentLine.removeAll()
                parent.onFinishDrawing()
            }
        }
    }
}

protocol SignatureNSViewDelegate: AnyObject {
    func didAddPoint(_ point: CGPoint)
    func didFinishLine()
}

class SignatureNSView: NSView {
    weak var delegate: SignatureNSViewDelegate?
    var lines: [[CGPoint]] = []
    var currentLine: [CGPoint] = []
    var strokeColor: NSColor = .white
    var strokeWidth: CGFloat = 3.0

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let context = NSGraphicsContext.current?.cgContext else { return }

        context.setStrokeColor(strokeColor.cgColor)
        context.setLineWidth(strokeWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)

        // Draw completed lines
        for line in lines {
            drawLine(line, in: context)
        }

        // Draw current line
        drawLine(currentLine, in: context)

        // Draw baseline
        context.setStrokeColor(NSColor.gray.withAlphaComponent(0.3).cgColor)
        context.setLineWidth(1)
        context.setLineDash(phase: 0, lengths: [5, 5])
        let y = bounds.height * 0.7
        context.move(to: CGPoint(x: 20, y: y))
        context.addLine(to: CGPoint(x: bounds.width - 20, y: y))
        context.strokePath()
    }

    private func drawLine(_ line: [CGPoint], in context: CGContext) {
        guard let first = line.first else { return }
        context.move(to: CGPoint(x: first.x, y: bounds.height - first.y))
        for point in line.dropFirst() {
            context.addLine(to: CGPoint(x: point.x, y: bounds.height - point.y))
        }
        context.strokePath()
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        delegate?.didAddPoint(CGPoint(x: point.x, y: bounds.height - point.y))
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        delegate?.didAddPoint(CGPoint(x: point.x, y: bounds.height - point.y))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        delegate?.didFinishLine()
        needsDisplay = true
    }

    override var acceptsFirstResponder: Bool { true }
}

// MARK: - Checkerboard

struct CheckerboardView: View {
    let size: CGFloat = 10

    var body: some View {
        Canvas { context, canvasSize in
            let rows = Int(canvasSize.height / size) + 1
            let cols = Int(canvasSize.width / size) + 1

            for row in 0..<rows {
                for col in 0..<cols {
                    if (row + col) % 2 == 0 {
                        let rect = CGRect(x: CGFloat(col) * size, y: CGFloat(row) * size, width: size, height: size)
                        context.fill(Path(rect), with: .color(.gray.opacity(0.2)))
                    }
                }
            }
        }
    }
}
