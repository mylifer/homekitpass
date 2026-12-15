import AVFoundation
import PhotosUI
import SwiftUI
import VisionKit

/// Kamerayla HomeKit / Matter QR kodunu veya etiketteki kurulum kodunu tarar.
struct ScannerView: View {
    let onResult: ((LabelScan) -> Void)?
    let onManualEntry: () -> Void
    let onSerial: ((String) -> Void)?
    let attachment: Data?

    init(onResult: @escaping (LabelScan) -> Void, onManualEntry: @escaping () -> Void) {
        self.onResult = onResult
        self.onManualEntry = onManualEntry
        onSerial = nil
        attachment = nil
    }

    init(attachment: Data?, onSerial: @escaping (String) -> Void) {
        self.attachment = attachment
        self.onSerial = onSerial
        onResult = nil
        onManualEntry = {}
    }

    @State private var liveSerials: [String] = []
    @State private var choices: [String] = []

    private enum CameraState {
        case checking
        case ready
        case denied
        case unsupported
    }

    @State private var cameraState: CameraState = .checking
    @State private var photoItem: PhotosPickerItem?
    @State private var isReadingPhoto = false
    @State private var numeric: LabelScan?
    @State private var photoError: String?

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()

            switch cameraState {
            case .checking:
                ProgressView().tint(.white)
            case .ready:
                if isReadingPhoto || !choices.isEmpty {
                    ProgressView().tint(.white)
                } else {
                    DataScannerRepresentable(numeric: $numeric, serialMode: onSerial != nil, serials: $liveSerials) { result in
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        onResult?(result)
                    }
                    .ignoresSafeArea()
                }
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
        .confirmationDialog("Etiketteki S/N ile karşılaştırıp seç", isPresented: Binding(
            get: { !choices.isEmpty }, set: { if !$0 { choices = [] } }
        ), titleVisibility: .visible) {
            ForEach(choices, id: \.self) { value in
                Button(value) { onSerial?(value) }
            }
            Button("Vazgeç", role: .cancel) {}
        }
        .alert(onSerial == nil ? "Kod bulunamadı" : "Seri numarası okunamadı", isPresented: Binding(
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
            if onSerial != nil {
                Button("Okunanları incele (\(liveSerials.count))", systemImage: "barcode.viewfinder") {
                    choices = liveSerials
                    liveSerials = []
                }
                .buttonStyle(.borderedProminent)
                .disabled(liveSerials.isEmpty || isReadingPhoto)
            }
            if let numeric {
                Button("Yalnızca sayısal kodu kullan") { onResult?(numeric) }
                    .buttonStyle(.borderedProminent)
                    .disabled(isReadingPhoto)
            }
            Text(onSerial == nil ? "QR kodunu, modeli ve S/N etiketini birlikte göster" :
                 "S/N yazısını veya yanındaki barkodu göster. Seçtiğin değer yalnızca seri numarası alanına aktarılır.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
            HStack(spacing: 12) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label(isReadingPhoto ? "Okunuyor…" : "Fotoğraftan", systemImage: "photo")
                        .frame(maxWidth: .infinity)
                }
                .disabled(isReadingPhoto)
                if onSerial == nil {
                    Button("Elle gir", systemImage: "keyboard", action: onManualEntry)
                } else if let attachment {
                    Button("Ekten oku", systemImage: "paperclip") {
                        Task {
                            isReadingPhoto = true
                            defer { isReadingPhoto = false }
                            guard let image = UIImage(data: attachment) else {
                                photoError = "Ek açılamadı."
                                return
                            }
                            await readSerials(image)
                        }
                    }.disabled(isReadingPhoto)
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
    private func readSerials(_ image: UIImage) async {
        liveSerials = []
        choices = await ImageCodeReader.serials(from: image)
        if choices.isEmpty { photoError = "S/N yazısını ve barkodu yakından çek veya seri numarasını elle gir." }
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
        if onSerial != nil {
            await readSerials(image)
        } else if let result = await ImageCodeReader.read(from: image).scan {
            onResult?(result)
        } else {
            photoError = "Bu fotoğrafta HomeKit veya Matter kodu bulunamadı. Kodu elle girebilirsiniz."
        }
    }
}

/// VisionKit `DataScannerViewController` için SwiftUI sarmalayıcısı.
private struct DataScannerRepresentable: UIViewControllerRepresentable {
    @Binding var numeric: LabelScan?
    let serialMode: Bool
    @Binding var serials: [String]
    let onResult: (LabelScan) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: ImageCodeReader.serialTypes), .text()],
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
        coordinator.pending?.cancel()
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(numeric: $numeric, serials: serialMode ? $serials : nil, onResult: onResult)
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onResult: (LabelScan) -> Void
        private(set) var delivered = false

        let numeric: Binding<LabelScan?>
        var pending: Task<Void, Never>?
        private var currentQR: ScanResult?
        private var lines: [String] = []

        let serials: Binding<[String]>?

        init(numeric: Binding<LabelScan?>, serials: Binding<[String]>?, onResult: @escaping (LabelScan) -> Void) {
            self.numeric = numeric
            self.serials = serials
            self.onResult = onResult
        }

        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            handle(allItems, scanner: scanner)
        }

        func dataScanner(_ scanner: DataScannerViewController, didUpdate items: [RecognizedItem], allItems: [RecognizedItem]) {
            handle(allItems, scanner: scanner)
        }

        func dataScanner(_ scanner: DataScannerViewController, didRemove items: [RecognizedItem], allItems: [RecognizedItem]) {
            handle(allItems, scanner: scanner)
        }

        func dataScanner(_ scanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            guard serials == nil else { return }
            if case .barcode(let barcode) = item, barcode.observation.symbology == .qr, let raw = barcode.payloadStringValue, SerialReader.tagged(raw).isEmpty,
               let code = SetupCodeParser.parse(raw) { deliver(code, scanner: scanner) }
        }

        private func handle(_ items: [RecognizedItem], scanner: DataScannerViewController) {
            guard !delivered else { return }
            lines = items.compactMap {
                if case .text(let text) = $0 { return text.transcript }
                return nil
            }
            if let serials {
                let raw = items.compactMap { item -> String? in
                    guard case .barcode(let barcode) = item else { return nil }
                    return barcode.payloadStringValue
                }
                let found = SerialReader.candidates(lines: lines, barcodes: raw)
                if found != serials.wrappedValue { serials.wrappedValue = found }
                return
            }
            lines += SerialReader.serialLines(items.compactMap {
                guard case .barcode(let barcode) = $0 else { return nil }
                return barcode.payloadStringValue
            })
            let codes = items.compactMap { item -> ScanResult? in
                guard case .barcode(let barcode) = item, barcode.observation.symbology == .qr, let raw = barcode.payloadStringValue, SerialReader.tagged(raw).isEmpty else { return nil }
                return SetupCodeParser.parse(raw)
            }
            let full = codes.filter(\.isFullPayload)
            if let first = full.first, full.contains(where: { $0 != first }) {
                pending?.cancel()
                currentQR = nil
                numeric.wrappedValue = nil
                lines = []
                return
            }
            let qr = codes.first(where: \.isFullPayload)
            let fallback = codes.first ?? ProductLabel.pairingCode(in: lines)
            numeric.wrappedValue = qr == nil ? fallback.map { LabelScan($0, lines: lines) } : nil
            // VisionKit often reports the printed PIN before resolving the QR.
            // Never close on OCR alone. Allow a brief window for nearby label fields.
            guard currentQR != qr else { return }
            currentQR = qr
            pending?.cancel()
            guard let qr else { return }
            pending = Task { [weak self, weak scanner] in
                do { try await Task.sleep(for: .milliseconds(850)) } catch { return }
                guard let scanner else { return }
                self?.deliver(qr, scanner: scanner)
            }
        }

        private func deliver(_ result: ScanResult, scanner: DataScannerViewController) {
            guard !delivered else { return }
            delivered = true
            pending?.cancel()
            scanner.stopScanning()
            onResult(LabelScan(result, lines: lines))
        }
    }
}
