import AVFoundation
import PhotosUI
import SwiftUI
import VisionKit

/// Kamerayla HomeKit / Matter QR kodunu veya etiketteki kurulum kodunu tarar.
struct ScannerView: View {
    let onResult: (ScanResult) -> Void
    let onManualEntry: () -> Void

    private enum CameraState {
        case checking
        case ready
        case denied
        case unsupported
    }

    @State private var cameraState: CameraState = .checking
    @State private var photoItem: PhotosPickerItem?
    @State private var isReadingPhoto = false
    @State private var photoError: String?

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()

            switch cameraState {
            case .checking:
                ProgressView().tint(.white)
            case .ready:
                DataScannerRepresentable { result in
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    onResult(result)
                }
                .ignoresSafeArea()
            case .denied:
                unavailable(
                    title: "Kamera izni yok",
                    message: "Kodu taramak için Ayarlar > HomePass > Kamera iznini açın ya da fotoğraftan seçin."
                )
            case .unsupported:
                unavailable(
                    title: "Tarayıcı desteklenmiyor",
                    message: "Bu cihazda canlı tarama kullanılamıyor. Etiketin fotoğrafını seçebilir veya kodu elle girebilirsiniz."
                )
            }

            controls
        }
        .task { await checkCamera() }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await readPhoto(item) }
        }
        .alert("Kod bulunamadı", isPresented: Binding(
            get: { photoError != nil },
            set: { if !$0 { photoError = nil } }
        )) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(photoError ?? "")
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Text("QR kodunu veya eşleştirme numarasını kameraya göster")
                .font(.subheadline)
                .multilineTextAlignment(.center)
            HStack(spacing: 12) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label(isReadingPhoto ? "Okunuyor…" : "Fotoğraftan", systemImage: "photo")
                        .frame(maxWidth: .infinity)
                }
                .disabled(isReadingPhoto)
                Button {
                    onManualEntry()
                } label: {
                    Label("Elle gir", systemImage: "keyboard")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding()
    }

    private func unavailable(title: String, message: String) -> some View {
        ContentUnavailableView(title, systemImage: "camera.fill", description: Text(message))
            .foregroundStyle(.white)
    }

    @MainActor
    private func checkCamera() async {
        guard DataScannerViewController.isSupported else {
            cameraState = .unsupported
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                cameraState = .denied
                return
            }
        default:
            cameraState = .denied
            return
        }
        cameraState = DataScannerViewController.isAvailable ? .ready : .denied
    }

    @MainActor
    private func readPhoto(_ item: PhotosPickerItem) async {
        isReadingPhoto = true
        defer {
            isReadingPhoto = false
            photoItem = nil
        }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            photoError = "Fotoğraf açılamadı."
            return
        }
        if let result = await ImageCodeReader.read(from: image) {
            onResult(result)
        } else {
            photoError = "Bu fotoğrafta HomeKit veya Matter kodu bulunamadı. Kodu elle girebilirsiniz."
        }
    }
}

/// VisionKit `DataScannerViewController` için SwiftUI sarmalayıcısı.
private struct DataScannerRepresentable: UIViewControllerRepresentable {
    let onResult: (ScanResult) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr]), .text()],
            qualityLevel: .accurate,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        if !scanner.isScanning && !context.coordinator.delivered {
            try? scanner.startScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onResult: onResult)
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onResult: (ScanResult) -> Void
        private(set) var delivered = false

        init(onResult: @escaping (ScanResult) -> Void) {
            self.onResult = onResult
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            handle(allItems, scanner: dataScanner)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            handle(allItems, scanner: dataScanner)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            handle([item], scanner: dataScanner)
        }

        private func handle(_ items: [RecognizedItem], scanner: DataScannerViewController) {
            guard !delivered else { return }

            var textResult: ScanResult?
            for item in items {
                switch item {
                case .barcode(let barcode):
                    // QR kod, kurulum kimliğini de içerdiği için her zaman tercih edilir.
                    if let string = barcode.payloadStringValue,
                       let result = SetupCodeParser.parse(string), result.isFullPayload {
                        deliver(result, scanner: scanner)
                        return
                    }
                case .text(let text):
                    if textResult == nil {
                        textResult = SetupCodeParser.parse(text.transcript)
                    }
                @unknown default:
                    break
                }
            }
            if let textResult {
                deliver(textResult, scanner: scanner)
            }
        }

        private func deliver(_ result: ScanResult, scanner: DataScannerViewController) {
            delivered = true
            scanner.stopScanning()
            onResult(result)
        }
    }
}
