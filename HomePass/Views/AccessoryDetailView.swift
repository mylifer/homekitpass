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
    @State private var printConfirm = false
    @State private var showPhoto = false
    @Environment(\.dynamicTypeSize) private var textSize

    private var resolvedDetails: AccessoryDraft {
        var details = AccessoryDraft(accessory: accessory)
        details.resolveProduct()
        return details
    }

    var body: some View {
        let details = resolvedDetails
        ScrollView {
            VStack(spacing: 30) {
                VStack(spacing: 8) {
                    if accessory.devicePhoto != nil { ProductImage(item: accessory, size: 108) }
                    if accessory.setupCode.isEmpty {
                        Button("Kod ekle", systemImage: "qrcode.viewfinder") { isEditing = true }
                            .buttonStyle(.borderedProminent)
                    } else {
                        Button { showCode = true } label: {
                            if mask {
                                Label("Kodu göster", systemImage: "eye").padding(12).vaultGlass()
                            } else { PairingLabel(standard: accessory.ecosystem, code: accessory.setupCode) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(accessory.ecosystem.displayName) kurulum kodunu göster")
                        .padding(.bottom, 16)
                    }
                    Text(accessory.displayName).font(.title3.bold())
                    Text(accessory.category == .unknown ? accessory.ecosystem.displayName : accessory.category.displayName)
                        .font(.subheadline.weight(.medium)).foregroundStyle(Color.accentColor)
                }
                .multilineTextAlignment(.center)
                .padding(.vertical, 18)

                card {
                    if !details.productName.isEmpty && details.productName != accessory.displayName {
                        field("Ürün adı", details.productName)
                        Divider()
                    }
                    let stacked = textSize.isAccessibilitySize
                    let layout = stacked ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 16))
                    layout {
                        field("Üretici", details.manufacturer)
                        Divider()
                        field("Model", details.model)
                    }.fixedSize(horizontal: false, vertical: true)
                    Divider()
                    if details.serialNumber.isEmpty {
                        Button("Seri numarası ekle", systemImage: "barcode.viewfinder") { addingSerial = true }
                    } else {
                        HStack {
                            field("Seri numarası", details.serialNumber)
                            Spacer()
                            Button {
                                CodeClipboard.copy(details.serialNumber)
                                copiedSerial = true
                            } label: {
                                Image(systemName: copiedSerial ? "checkmark" : "doc.on.doc")
                                    .frame(width: 44, height: 44)
                            }
                            .accessibilityLabel(copiedSerial ? "Kopyalandı" : "Seri numarasını kopyala")
                            .task(id: copiedSerial) {
                                guard copiedSerial else { return }
                                try? await Task.sleep(for: .seconds(2))
                                copiedSerial = false
                            }
                        }
                    }
                    if details.model.isEmpty || details.manufacturer.isEmpty {
                        Button("Ürün bilgilerini tamamla", systemImage: "wand.and.stars") { isEditing = true }
                    }
                    if let home = accessory.homeName {
                        Divider()
                        field("Apple Ev", home)
                    }
                    if let version = accessory.firmware, !version.isEmpty {
                        Divider()
                        field("Aygıt yazılımı", version)
                    }
                    if !accessory.room.isEmpty {
                        Divider()
                        field("Oda", accessory.room)
                    }
                }

                card { InventoryPanel(item: accessory) }
                    .scrollTransition(.interactive, axis: .vertical) { [reduce] view, phase in
                        view.opacity(reduce || phase.isIdentity ? 1 : 0.75)
                            .scaleEffect(reduce || phase.isIdentity ? 1 : 0.98)
                    }

                card {
                    field("Notlar", accessory.notes, empty: "Not yok")
                    Divider()
                    if let data = accessory.attachment, let image = UIImage(data: data) {
                        Button { showPhoto = true } label: {
                            HStack {
                                field("Ekler", "Etiket fotoğrafı")
                                Image(uiImage: image).resizable().scaledToFill()
                                    .frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 10))
                                Image(systemName: "chevron.right").foregroundStyle(.secondary)
                            }
                        }.buttonStyle(.plain)
                    } else {
                        field("Ekler", "", empty: "Ek yok")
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
                    Button("Kurulum kodunu göster", systemImage: "qrcode") { showCode = true }
                    Button("Kodu kopyala", systemImage: "doc.on.doc", action: copyCode)
                    }
                    Button(accessory.isFavorite ? "Favorilerden çıkar" : "Favorilere ekle",
                           systemImage: accessory.isFavorite ? "star.slash" : "star") {
                        accessory.isFavorite.toggle()
                        accessory.updatedAt = Date()
                    }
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
        .overlay(alignment: .bottom) {
            if copied && !showCode {
                Text("Kod kopyalandı").transition(reduce ? .identity : .move(edge: .bottom).combined(with: .opacity)).padding().background(.regularMaterial, in: Capsule())
            }
        }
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
        .sheet(isPresented: $showCode) {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 22) {
                        if let payload = accessory.setupPayload {
                            QRCodeCard(payload: payload, standard: accessory.ecosystem)
                        }
                        Text(accessory.setupCode)
                            .font(.title.bold().monospacedDigit()).textSelection(.enabled)
                        Button(copied ? "Kopyalandı" : "Kodu kopyala",
                               systemImage: copied ? "checkmark" : "doc.on.doc", action: copyCode)
                            .buttonStyle(.borderedProminent)
                        if let id = accessory.setupID { Text("Kurulum kimliği · \(id)") }
                        if let payload = accessory.setupPayload {
                            Text(payload).font(.caption.monospaced()).textSelection(.enabled)
                        }
                    }.padding().frame(maxWidth: .infinity)
                }
                .navigationTitle(accessory.ecosystem.displayName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Bitti") { showCode = false } }
            }
            .presentationDetents(accessory.setupPayload == nil ? [.medium, .large] : [.large])
        }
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

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 20, content: content)
            .padding(20)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func field(_ title: String, _ value: String, empty: String = "Belirtilmedi") -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.footnote).foregroundStyle(.secondary)
            Text(value.isEmpty ? empty : value).textSelection(.enabled)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func copyCode() {
        CodeClipboard.copy(accessory.setupCode)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}

private struct PairingMark: View {
    let standard: Ecosystem

    var body: some View {
        Image(standard == .homeKit ? .homeKitMark : .matterMark)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: 30, height: 30)
            .foregroundStyle(.black)
            .accessibilityHidden(true)
    }
}

private struct PairingLabel: View {
    let standard: Ecosystem
    let code: String

    var body: some View {
        let digits = SetupCodeFormatter.digits(code)
        HStack(spacing: 6) {
            PairingMark(standard: standard)
            if standard == .homeKit && digits.count == 8 {
                Text("\(digits.prefix(4))\n\(digits.suffix(4))")
            } else {
                Text(code).lineLimit(2).minimumScaleFactor(0.6)
            }
        }
        .font(.system(.subheadline, design: .monospaced).bold())
        .foregroundStyle(.black)
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.black, lineWidth: 2))
        .frame(minHeight: 44)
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
                    PairingMark(standard: standard)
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
