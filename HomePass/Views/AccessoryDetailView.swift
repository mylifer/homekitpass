import SwiftData
import SwiftUI

struct AccessoryDetailView: View {
    @Bindable var accessory: Accessory

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Environment(\.accessibilityReduceMotion) private var reduce
    @AppStorage("maskPIN") private var mask = false
    @State private var isEditing = false
    @State private var confirmDelete = false
    @State private var copied = false
    @State private var addingSerial = false
    @State private var copiedSerial = false
    @State private var showCode = false
    @State private var revealed = false
    @State private var printConfirm = false
    @State private var showPhoto = false
    @State private var findPicture = false
    @Environment(\.dynamicTypeSize) private var textSize

    private var resolvedDetails: AccessoryDraft {
        var details = AccessoryDraft(accessory: accessory)
        details.resolveProduct()
        return details
    }

    var body: some View {
        let details = resolvedDetails
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Button { findPicture = true } label: {
                        ProductImage(item: accessory, size: accessory.devicePhoto == nil ? 88 : 132)
                    }
                    .buttonStyle(.plain).padding(.bottom, 6)
                    .accessibilityLabel("Cihaz görseli")
                    Text(accessory.displayName).font(.title2.bold())
                    Text([accessory.kind == .unknown ? "" : accessory.kind.displayName, accessory.room]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(.secondary)
                    if accessory.devicePhoto == nil {
                        Button("Görsel bul", systemImage: "photo.badge.plus") { findPicture = true }
                            .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.small).padding(.top, 4)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.bottom, 8)

                codeCard

                let facts = [("Ürün adı", details.productName == accessory.displayName ? "" : details.productName),
                             ("Üretici", Accessory.brand(details.manufacturer)), ("Model", details.model),
                             ("Apple Ev", accessory.homeName ?? ""), ("Aygıt yazılımı", accessory.firmware ?? "")]
                    .filter { !$0.1.isEmpty }
                card {
                    ForEach(facts, id: \.0) { fact in
                        field(fact.0, fact.1)
                        Divider()
                    }
                    if details.serialNumber.isEmpty {
                        Button("Seri numarası ekle", systemImage: "barcode.viewfinder") { addingSerial = true }
                    } else {
                        field("Seri numarası", details.serialNumber)
                        Button {
                            CodeClipboard.copy(details.serialNumber)
                            copiedSerial = true
                        } label: {
                            Label(copiedSerial ? "Kopyalandı" : "Seri numarasını kopyala",
                                  systemImage: copiedSerial ? "checkmark" : "doc.on.doc")
                        }
                        .task(id: copiedSerial) {
                            guard copiedSerial else { return }
                            try? await Task.sleep(for: CodeClipboard.notice)
                            copiedSerial = false
                        }
                    }
                    if details.model.isEmpty || details.manufacturer.isEmpty {
                        Divider()
                        Button("Ürün bilgilerini tamamla", systemImage: "wand.and.stars") { isEditing = true }
                    }
                }

                card { InventoryPanel(item: accessory) }
                    .scrollTransition(.interactive, axis: .vertical) { [reduce] view, phase in
                        view.opacity(reduce || phase.isIdentity ? 1 : 0.75)
                            .scaleEffect(reduce || phase.isIdentity ? 1 : 0.98)
                    }

                let photo = accessory.attachment.flatMap { UIImage(data: $0) }
                if !accessory.notes.isEmpty || photo != nil {
                    card {
                        if !accessory.notes.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Notlar").font(.headline)
                                Text(accessory.notes).textSelection(.enabled)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if !accessory.notes.isEmpty && photo != nil { Divider() }
                        if let photo {
                            Button { showPhoto = true } label: {
                                HStack {
                                    Text("Etiket fotoğrafı")
                                    Spacer()
                                    Image(uiImage: photo).resizable().scaledToFill()
                                        .frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 10))
                                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }

                VStack(spacing: 4) {
                    Text("Son değişiklik · \(accessory.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    Text("Eklendi · \(accessory.createdAt.formatted(date: .abbreviated, time: .shortened))")
                }
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: 600)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    if !accessory.setupCode.isEmpty {
                        Button("Kodu kopyala", systemImage: "doc.on.doc", action: copyCode)
                    }
                    Button(accessory.isFavorite ? "Favorilerden çıkar" : "Favorilere ekle",
                           systemImage: accessory.isFavorite ? "star.slash" : "star") {
                        accessory.isFavorite.toggle()
                        accessory.updatedAt = Date()
                    }
                    Button(accessory.devicePhoto == nil ? "Görsel ekle" : "Görseli değiştir", systemImage: "photo") { findPicture = true }
                    if accessory.setupPayload != nil {
                        Button("QR etiketi yazdır", systemImage: "printer") { printConfirm = true }
                    }
                    Button("Sil", systemImage: "trash", role: .destructive) { confirmDelete = true }
                } label: { Label("Diğer", systemImage: "ellipsis") }
                Button("Düzenle", systemImage: "pencil") { isEditing = true }
            }
        }
        .confirmationDialog("Kurulum QR kodu yazıcıya gönderilecek", isPresented: $printConfirm, titleVisibility: .visible) {
            Button("Yazıcı seç") {
                guard let payload = accessory.setupPayload else { return }
                guard let image = QRCodeGenerator.image(for: payload, scale: 24) else { return }
                let controller = UIPrintInteractionController.shared
                let size = CGSize(width: image.size.width + 240, height: image.size.height + 240)
                controller.printingItem = UIGraphicsImageRenderer(size: size).image { renderer in
                    UIColor.white.setFill()
                    renderer.fill(CGRect(origin: .zero, size: size))
                    image.draw(at: CGPoint(x: 120, y: 120))
                }
                controller.present(animated: true)
            }
        } message: { Text("Yalnızca güvendiğin bir yazıcıyı kullan ve etiketi güvenli bir yerde sakla.") }
        .sensoryFeedback(.selection, trigger: accessory.isFavorite)
        .animation(reduce ? nil : .snappy, value: copied)
        .sheet(isPresented: $showPhoto) {
            NavigationStack {
                if let data = accessory.attachment, let photo = UIImage(data: data) {
                    Image(uiImage: photo).resizable().scaledToFit()
                        .toolbar { Button("Bitti") { showPhoto = false } }
                }
            }
        }
        .sheet(isPresented: $showCode) { SetupCodeSheet(accessory: accessory) }
        .sheet(isPresented: $findPicture) { ProductPictureSheet(item: accessory, product: details.productName) }
        .onAppear { HomeTrace.record(.detail) }
        .sheet(isPresented: $addingSerial) {
            SerialEditor(item: accessory)
        }
        .sheet(isPresented: $isEditing) {
            NavigationStack {
                AccessoryFormView(draft: details, editing: accessory)
            }
        }
        .confirmationDialog("\(accessory.displayName) silinsin mi?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                accessory.archive()
                dismiss()
            }
        } message: {
            Text("Ayarlar → Son Silinenler bölümünden 30 gün içinde geri yükleyebilirsin.")
        }
    }

    private var codeCard: some View {
        VStack(spacing: 18) {
            if accessory.setupCode.isEmpty {
                Label("Kurulum kodu eksik", systemImage: "key.slash").font(.headline).foregroundStyle(.orange)
                Button { isEditing = true } label: {
                    Label("Kod ekle", systemImage: "qrcode.viewfinder").frame(maxWidth: .infinity)
                }.buttonStyle(.borderedProminent)
            } else {
                let hidden = mask && !revealed
                PairingLabel(standard: accessory.ecosystem, code: accessory.setupCode, hidden: hidden)
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityLabel(hidden ? "Kod gizli" : accessory.setupCode)
                if mask {
                    Button(revealed ? "Kodu gizle" : "Kodu göster", systemImage: revealed ? "eye.slash" : "eye") { revealed.toggle() }
                }
                let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    Button(action: copyCode) {
                        Label(copied ? "Kopyalandı" : "Kopyala", systemImage: copied ? "checkmark" : "doc.on.doc").frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent)
                    if accessory.setupPayload != nil {
                        Button { showCode = true } label: {
                            Label("QR kodu", systemImage: "qrcode").frame(maxWidth: .infinity)
                        }.buttonStyle(.bordered)
                    }
                }
            }
        }
        .controlSize(.large)
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14, content: content)
            .padding(20)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func field(_ title: String, _ value: String) -> some View {
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 16))
        return layout {
            Text(title).foregroundStyle(.secondary)
            Text(value).textSelection(.enabled).multilineTextAlignment(textSize.isAccessibilitySize ? .leading : .trailing)
                .frame(maxWidth: .infinity, alignment: textSize.isAccessibilitySize ? .leading : .trailing)
        }
    }

    private func copyCode() {
        CodeClipboard.copy(accessory.setupCode)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        copied = true
        Task {
            try? await Task.sleep(for: CodeClipboard.notice)
            copied = false
        }
    }
}

private struct PairingMark: View {
    let standard: Ecosystem
    var size: CGFloat = 30

    var body: some View {
        Image(standard == .homeKit ? .homeKitMark : .matterMark)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// Looks like the sticker that comes with the device: the mark, then the code in two rows.
private struct PairingLabel: View {
    let standard: Ecosystem
    let code: String
    let hidden: Bool

    var body: some View {
        let digits = SetupCodeFormatter.digits(code)
        let text = standard == .homeKit && digits.count == 8 ? "\(digits.prefix(4))\n\(digits.suffix(4))" : code
        HStack(spacing: 9) {
            PairingMark(standard: standard, size: 46)
            Text(hidden ? String(text.map { $0.isNumber ? "•" : $0 }) : text)
                .lineLimit(2).minimumScaleFactor(0.6)
        }
        .font(.system(.title2, design: .monospaced).bold())
        .foregroundStyle(.black)
        .padding(.horizontal, 14).padding(.vertical, 9)
        .background(.white, in: RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(.black, lineWidth: 3))
    }
}

struct SetupCodeSheet: View {
    let accessory: Accessory
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    if let payload = accessory.setupPayload {
                        QRCodeCard(payload: payload, standard: accessory.ecosystem)
                    }
                    Text(accessory.setupCode)
                        .font(.title.bold().monospacedDigit()).textSelection(.enabled)
                    Button(copied ? "Kopyalandı" : "Kodu kopyala", systemImage: copied ? "checkmark" : "doc.on.doc") {
                        CodeClipboard.copy(accessory.setupCode)
                        copied = true
                    }
                    .buttonStyle(.borderedProminent)
                    .sensoryFeedback(.success, trigger: copied) { _, now in now }
                    if let id = accessory.setupID { Text("Kurulum kimliği · \(id)") }
                    if let payload = accessory.setupPayload {
                        Text(payload).font(.caption.monospaced()).textSelection(.enabled)
                    }
                }.padding().frame(maxWidth: .infinity)
            }
            .navigationTitle(accessory.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Bitti") { dismiss() } }
        }
        .presentationDetents(accessory.setupPayload == nil ? [.medium, .large] : [.large])
        .task(id: copied) {
            guard copied else { return }
            do { try await Task.sleep(for: CodeClipboard.notice) } catch { return }
            copied = false
        }
    }
}

struct QRCodeCard: View {
    let payload: String
    let standard: Ecosystem

    var body: some View {
        Group {
            if let image = QRCodeGenerator.image(for: payload) {
                VStack(spacing: 0) {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .padding(20)
                    PairingMark(standard: standard).foregroundStyle(.black)
                        .padding(.bottom, 16)
                }
                .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .frame(maxWidth: 260)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(standard.displayName) kurulum QR kodu")
            }
        }
        .padding(.top, 8)
    }
}
