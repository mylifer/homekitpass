import ImageIO
import UIKit
import Vision

/// Fotoğraf arşivinden seçilen görsellerde QR kodu veya kurulum kodu metni arar.
enum ImageCodeReader {
    static func read(from image: UIImage) async -> ScanResult? {
        guard let cgImage = image.cgImage else { return nil }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return await Task.detached(priority: .userInitiated) {
            ImageCodeReader.read(cgImage: cgImage, orientation: orientation)
        }.value
    }

    private static func read(cgImage: CGImage, orientation: CGImagePropertyOrientation) -> ScanResult? {
        let barcodeRequest = VNDetectBarcodesRequest()
        barcodeRequest.symbologies = [.qr]

        let textRequest = VNRecognizeTextRequest()
        textRequest.recognitionLevel = .accurate
        textRequest.usesLanguageCorrection = false

        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
        do {
            try handler.perform([barcodeRequest, textRequest])
        } catch {
            return nil
        }

        for observation in barcodeRequest.results ?? [] {
            if let string = observation.payloadStringValue, let result = SetupCodeParser.parse(string) {
                return result
            }
        }

        let lines = (textRequest.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        for line in lines {
            if let result = SetupCodeParser.parse(line) { return result }
        }
        // Kod birden fazla satıra bölünmüş olabilir.
        return SetupCodeParser.parse(lines.joined(separator: " "))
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
