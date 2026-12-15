import ImageIO
import UIKit
import Vision

/// Fotoğraf arşivinden seçilen görsellerde QR kodu veya kurulum kodu metni arar.
enum ImageCodeReader {
    static let serialTypes: [VNBarcodeSymbology] = [.code128, .code39, .code93, .dataMatrix, .qr]

    static func serials(from image: UIImage) async -> [String] {
        guard let cg = image.cgImage else { return [] }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return await Task.detached(priority: .userInitiated) {
            let codes = VNDetectBarcodesRequest()
            codes.symbologies = serialTypes
            let text = VNRecognizeTextRequest()
            text.recognitionLevel = .accurate
            text.usesLanguageCorrection = false
            try? VNImageRequestHandler(cgImage: cg, orientation: orientation).perform([codes, text])
            let rows = (text.results ?? []).compactMap { observation -> (String, CGRect)? in
                guard let value = observation.topCandidates(1).first?.string else { return nil }
                return (value, observation.boundingBox)
            }
            return SerialReader.candidates(
                lines: rows.map { $0.0 } + SerialReader.screenRows(rows).map { "S/N: " + $0 },
                barcodes: (codes.results ?? []).compactMap { $0.payloadStringValue })
        }.value
    }

    static func read(from image: UIImage) async -> (scan: LabelScan?, label: ProductLabel) {
        guard let cgImage = image.cgImage else { return (nil, ProductLabel()) }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return await Task.detached(priority: .userInitiated) {
            ImageCodeReader.read(cgImage: cgImage, orientation: orientation)
        }.value
    }

    private static func read(cgImage: CGImage, orientation: CGImagePropertyOrientation) -> (LabelScan?, ProductLabel) {
        let barcodeRequest = VNDetectBarcodesRequest()
        barcodeRequest.symbologies = serialTypes
        let textRequest = VNRecognizeTextRequest()
        textRequest.recognitionLevel = .accurate
        textRequest.usesLanguageCorrection = false
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
        try? handler.perform([barcodeRequest, textRequest])
        let lines = (textRequest.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        let codes = barcodeRequest.results ?? []
        let raw = codes.compactMap { $0.payloadStringValue }
        let qr = codes.filter { $0.symbology == .qr }.compactMap { $0.payloadStringValue }
            .filter { SerialReader.tagged($0).isEmpty }.compactMap(SetupCodeParser.parse)
        let full = qr.filter(\.isFullPayload)
        if let first = full.first, full.contains(where: { $0 != first }) { return (nil, ProductLabel()) }
        let result = qr.first(where: \.isFullPayload) ?? qr.first ?? ProductLabel.pairingCode(in: lines)
        return (result.map { LabelScan($0, lines: lines, barcodes: raw) }, ProductLabel(lines: lines, barcodes: raw))
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
