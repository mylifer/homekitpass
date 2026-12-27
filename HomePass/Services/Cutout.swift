import CoreImage
import Vision

// Lifts the product out of its background on the device itself. Nothing is uploaded.
enum Cutout {
    static func subject(of image: CGImage) throws -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        try handler.perform([request])
        guard let found = request.results?.first, !found.allInstances.isEmpty else { return nil }
        let buffer = try found.generateMaskedImage(ofInstances: found.allInstances, from: handler, croppedToInstancesExtent: true)
        let picture = CIImage(cvPixelBuffer: buffer)
        return CIContext().createCGImage(picture, from: picture.extent)
    }

    // A picture that already has a clear background needs no lifting.
    static func isClear(_ image: CGImage) -> Bool {
        let side = 24
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        return pixels.withUnsafeMutableBytes { bytes in
            guard let context = CGContext(data: bytes.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                          bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return stride(from: 3, to: bytes.count, by: 4).filter { bytes[$0] < 16 }.count > side
        }
    }
}
