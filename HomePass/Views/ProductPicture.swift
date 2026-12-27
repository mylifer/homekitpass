import PhotosUI
import SafariServices
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ProductPicture {
    let plain: Data
    let cut: Data?

    static func prepare(_ image: UIImage) async -> ProductPicture? {
        await Task.detached(priority: .userInitiated) {
            guard let source = fit(image, 1200, opaque: false), let pixels = source.cgImage,
                  let plain = fit(source, 700, opaque: true)?.jpegData(compressionQuality: 0.87) else { return nil }
            var lifted: CGImage? = pixels
            if !Cutout.isClear(pixels) { lifted = try? Cutout.subject(of: pixels) }
            return ProductPicture(plain: plain, cut: lifted.flatMap { fit(UIImage(cgImage: $0), 512, opaque: false)?.pngData() })
        }.value
    }

    private static func fit(_ image: UIImage, _ side: CGFloat, opaque: Bool) -> UIImage? {
        guard image.size.width > 0, image.size.height > 0 else { return nil }
        let scale = min(1, side / max(image.size.width, image.size.height))
        let size = CGSize(width: max(1, (image.size.width * scale).rounded()), height: max(1, (image.size.height * scale).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = opaque
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            if opaque { UIColor.white.setFill(); context.fill(CGRect(origin: .zero, size: size)) }
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

struct ProductPictureSheet: View {
    let item: Accessory
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var query: String
    @State private var picture: ProductPicture?
    @State private var erase = true
    @State private var busy = false
    @State private var searching = false
    @State private var shooting = false
    @State private var pick: PhotosPickerItem?
    @State private var error = ""

    init(item: Accessory, product: String) {
        self.item = item
        _query = State(initialValue: Self.words(item, product: product))
    }

    // Only the brand and the product. A name the user gave is used when nothing else is known, and stays editable.
    static func words(_ item: Accessory, product: String) -> String {
        let name = product.isEmpty && item.model.isEmpty ? item.displayName : product
        var parts: [String] = []
        for part in [item.brand, name, item.model] where !part.isEmpty {
            if parts.contains(where: { $0.localizedCaseInsensitiveContains(part) }) { continue }
            parts.removeAll { part.localizedCaseInsensitiveContains($0) }
            parts.append(part)
        }
        return parts.joined(separator: " ")
    }

    private var address: URL? {
        var link = URLComponents(string: "https://www.google.com/search")
        link?.queryItems = [URLQueryItem(name: "udm", value: "2"), URLQueryItem(name: "q", value: query)]
        return link?.url
    }

    private var chosen: Data? { erase ? picture?.cut ?? picture?.plain : picture?.plain }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Group {
                        if busy {
                            ProgressView("Arka plan siliniyor…")
                        } else if let chosen {
                            PictureView(data: chosen, size: 170)
                        } else {
                            ProductImage(item: item, size: 130)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 180)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(picture == nil ? "Şimdiki görsel" : "Yeni görsel")
                    if picture?.cut != nil {
                        Toggle("Arka planı sil", isOn: $erase)
                    } else if picture != nil {
                        Text("Arka plan ayrılamadı. Görsel olduğu gibi kullanılacak.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section {
                    TextField("Marka ve model", text: $query).autocorrectionDisabled()
                    Button("İnternette ara", systemImage: "magnifyingglass") { searching = true }
                        .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty)
                    HStack {
                        Text("Kopyaladığın görsel")
                        Spacer()
                        PasteButton(supportedContentTypes: [.image]) { paste($0) }
                            .buttonBorderShape(.capsule)
                    }
                } header: {
                    Text("İnternetten")
                } footer: {
                    Text("Açılan sayfada görsele basılı tut, Kopyala’yı seç, sonra Bitti’ye ve burada Yapıştır’a bas. Arama sitesine yalnızca yukarıdaki yazı gider.")
                }
                Section("Kendi fotoğrafın") {
                    PhotosPicker(selection: $pick, matching: .images) { Label("Fotoğraflardan seç", systemImage: "photo") }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Fotoğraf çek", systemImage: "camera") { shooting = true }
                    }
                }
                if item.devicePhoto != nil {
                    Section { Button("Görseli kaldır", role: .destructive) { store(nil) } }
                }
            }
            .disabled(busy)
            .navigationTitle("Cihaz görseli").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Kaydet") { store(chosen) }.disabled(busy || chosen == nil) }
            }
            .fullScreenCover(isPresented: $searching) {
                if let address { SafariPage(url: address).ignoresSafeArea() }
            }
            .fullScreenCover(isPresented: $shooting) {
                CameraShot { image in
                    shooting = false
                    if let image { Task { await use(image) } }
                }.ignoresSafeArea()
            }
            .onChange(of: pick) { _, pick in
                guard let pick else { return }
                Task {
                    let data = try? await pick.loadTransferable(type: Data.self)
                    await use(data.flatMap { UIImage(data: $0) })
                    self.pick = nil
                }
            }
            .alert("Olmadı", isPresented: Binding(get: { !error.isEmpty }, set: { if !$0 { error = "" } })) {
                Button("Tamam") {}
            } message: { Text(error) }
        }
    }

    private func paste(_ providers: [NSItemProvider]) {
        guard let provider = providers.first(where: { $0.canLoadObject(ofClass: UIImage.self) }) else {
            error = "Kopyalanan bir görsel bulunamadı. Görsele basılı tutup Kopyala’yı seç."
            return
        }
        busy = true
        _ = provider.loadObject(ofClass: UIImage.self) { image, _ in
            let image = image as? UIImage
            Task { @MainActor in await use(image) }
        }
    }

    @MainActor private func use(_ image: UIImage?) async {
        busy = true
        defer { busy = false }
        guard let image, let ready = await ProductPicture.prepare(image) else { error = "Görsel açılamadı. Başka bir görsel dene."; return }
        picture = ready
        erase = true
    }

    private func store(_ data: Data?) {
        item.devicePhoto = data
        item.updatedAt = .now
        do { try context.save(); dismiss() }
        catch { context.rollback(); self.error = "Kaydedilemedi." }
    }
}

// A lifted product stands on its own; a normal photo gets rounded corners.
struct PictureView: View {
    let data: Data
    let size: CGFloat

    var body: some View {
        if let image = UIImage(data: data) {
            if let pixels = image.cgImage, ![CGImageAlphaInfo.none, .noneSkipLast, .noneSkipFirst].contains(pixels.alphaInfo) {
                Image(uiImage: image).resizable().scaledToFit()
                    .frame(width: size, height: size)
                    .shadow(color: .black.opacity(0.28), radius: size * 0.035, y: size * 0.02)
            } else {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: size * 0.28))
            }
        }
    }
}

private struct SafariPage: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

private struct CameraShot: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controller = UIImagePickerController()
        controller.sourceType = .camera
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void
        init(done: @escaping (UIImage?) -> Void) { self.done = done }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.originalImage] as? UIImage)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
