import PhotosUI
import SwiftData
import SwiftUI

struct AccessoryFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }) private var allAccessories: [Accessory]

    @State private var draft: AccessoryDraft
    @State private var photo: PhotosPickerItem?
    @State private var suggested = AccessoryDraft()
    @State private var loading = false
    @State private var error: String?
    @State private var searching = false
    @StateObject private var linkedHome = HomeLibrary()
    @State private var pickingHome = false
    @State private var scanning = false
    @State private var scanningSerial = false
    @State private var duplicateWarning: String?
    private let editing: Accessory?

    private let onSave: (() -> Void)?
    init(draft: AccessoryDraft, editing: Accessory?, onSave: (() -> Void)? = nil) {
        self.onSave = onSave
        _draft = State(initialValue: draft)
        self.editing = editing
    }

    private var existingRooms: [String] {
        Array(Set(allAccessories.map(\.room).filter { !$0.isEmpty }))
            .sorted { $0.localizedCompare($1) == .orderedAscending }
    }

    private var codePlaceholder: String {
        draft.ecosystem == .homeKit ? "123-45-678" : "1234-567-8901"
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    CategoryIcon(category: draft.category, size: 48)
                    TextField("Aksesuar adı", text: $draft.name, axis: .vertical)
                        .font(.headline)
                        .textInputAutocapitalization(.sentences)
                }.padding(.vertical, 6)
                Button(draft.homeAccessoryID == nil ? "Apple Ev ile eşleştir" : "Apple Ev · " + (draft.homeName ?? ""),
                       systemImage: "house") { pickingHome = true }
                if draft.homeAccessoryID != nil {
                    Button("Bağlantıyı kaldır", role: .destructive) {
                        draft.homeAccessoryID = nil
                        draft.homeName = nil
                        draft.firmware = nil
                    }
                }

                HStack {
                    TextField("Oda", text: $draft.room)
                    if !existingRooms.isEmpty {
                        Menu {
                            ForEach(existingRooms, id: \.self) { room in
                                Button(room) { draft.room = room }
                            }
                        } label: {
                            Image(systemName: "chevron.up.chevron.down")
                        }
                    }
                }
                Picker("Kategori", selection: $draft.category) {
                    ForEach(AccessoryCategory.sortedForPicker) { category in
                        Label(category.displayName, systemImage: category.symbolName)
                            .tag(category)
                    }
                }
            }

            productFields
            if draft.ecosystem == .homeKit, HomeKitSetupPayload.isValidSetupID(draft.setupID) {
                HomeDiscoveryView(setupID: draft.setupID, draft: $draft).id(draft.setupID)
            }

            Section {
                Button("Etiketi tara veya fotoğraftan seç", systemImage: "qrcode.viewfinder") { scanning = true }
                Picker("Standart", selection: $draft.ecosystem) {
                    ForEach(Ecosystem.allCases) { ecosystem in
                        Text(ecosystem.displayName).tag(ecosystem)
                    }
                }
                .pickerStyle(.segmented)

                TextField(codePlaceholder, text: $draft.setupCode)
                    .keyboardType(.numberPad)
                    .font(.title3.monospacedDigit())
                    .onChange(of: draft.setupCode) { _, newValue in
                        let formatted = SetupCodeFormatter.format(newValue, for: draft.ecosystem)
                        if formatted != newValue { draft.setupCode = formatted }
                    }

                if draft.ecosystem == .homeKit {
                    TextField("Kurulum kimliği (isteğe bağlı, ör. 7XJF)", text: $draft.setupID)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .onChange(of: draft.setupID) { _, newValue in
                            let cleaned = String(newValue.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(4))
                            if cleaned != newValue { draft.setupID = cleaned }
                        }
                }

                if draft.resolvedPayload != nil {
                    Label("QR kod gösterilebilir", systemImage: "qrcode")
                        .foregroundStyle(.green)
                        .font(.footnote)
                }
            } header: {
                Text("Kurulum kodu")
            } footer: {
                codeFooter
            }
            .onChange(of: draft.ecosystem) { _, newValue in
                draft.setupCode = SetupCodeFormatter.format(draft.setupCode, for: newValue)
            }

            Section("Notlar") {
                TextField("Not ekle…", text: $draft.notes, axis: .vertical)
                    .lineLimit(3...8)
            }

            Section("Ekler") {
                if let data = draft.attachment, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 180)
                    Button("Fotoğrafı kaldır", role: .destructive) {
                        draft.attachment = nil
                        photo = nil
                    }
                }
                PhotosPicker(selection: $photo, matching: .images) {
                    Label(loading ? "Yükleniyor…" : "Etiket fotoğrafı seç", systemImage: "photo")
                }
                .disabled(loading)
                .task(id: photo) {
                    guard let photo else { return }
                    loading = true
                    defer { loading = false }
                    guard let data = try? await photo.loadTransferable(type: Data.self),
                          let image = UIImage(data: data),
                          let preview = await image.byPreparingThumbnail(ofSize: CGSize(width: 1800, height: 1800)),
                          let jpeg = preview.jpegData(compressionQuality: 0.88) else {
                        if !Task.isCancelled { error = "Fotoğraf okunamadı." }
                        return
                    }
                    let info = await ImageCodeReader.read(from: preview)
                    if !Task.isCancelled {
                        draft.attachment = jpeg
                        draft.fillLabel(info.label)
                    }
                }
            }
        }
        .sheet(isPresented: $scanningSerial) {
            NavigationStack {
                ScannerView(attachment: draft.attachment) { value in
                    draft.serialNumber = value
                    scanningSerial = false
                }
                .navigationTitle("Seri numarasını tara")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Vazgeç") { scanningSerial = false } }
            }
        }
        .sheet(isPresented: $searching) {
            ProductSearch { item in
                if draft.name.isEmpty || draft.name == draft.category.displayName || draft.name == draft.productName {
                    draft.name = item.name
                }
                draft.productName = item.name
                if !item.model.isEmpty { draft.model = item.model }
                if !item.vendor.isEmpty { draft.manufacturer = item.vendor }
                if draft.category == .unknown && draft.setupPayload == nil { draft.category = item.category }
            }
        }
        .task(id: draft.homeAccessoryID) {
            if let id = draft.homeAccessoryID, draft.serialNumber.isEmpty { linkedHome.start(only: id) }
            else { linkedHome.stop() }
        }
        .onDisappear { linkedHome.stop() }
        .onReceive(linkedHome.$devices) { devices in
            guard draft.serialNumber.isEmpty, let id = draft.homeAccessoryID,
                  let device = devices.first(where: { $0.id == id }), !device.serial.isEmpty else { return }
            draft.serialNumber = device.serial
        }
        .sheet(isPresented: $pickingHome) {
            HomePicker(current: draft.homeAccessoryID) { device in
                draft.link(device)
            }
        }
        .sheet(isPresented: $scanning) {
            NavigationStack {
                ScannerView { scan in
                    draft.attachLabel(scan)
                    scanning = false
                } onManualEntry: { scanning = false }
                .toolbar { Button("Vazgeç") { scanning = false } }
            }
        }
        .confirmationDialog("Benzer bir kayıt var", isPresented: Binding(
            get: { duplicateWarning != nil }, set: { if !$0 { duplicateWarning = nil } }
        ), titleVisibility: .visible) {
            Button("Yine de kaydet", action: commit)
        } message: { Text(duplicateWarning ?? "") }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: draft.matterIdentity, initial: true) { _, id in
            guard let catalog = MatterCatalog.shared else { return }
            if draft.productName == suggested.productName { draft.productName = "" }
            if draft.name == suggested.name { draft.name = "" }
            if draft.manufacturer == suggested.manufacturer { draft.manufacturer = "" }
            if draft.model == suggested.model { draft.model = "" }
            if draft.category == suggested.category { draft.category = .unknown }
            suggested = AccessoryDraft()
            if let id {
                let before = draft
                draft.fillProduct(id, from: catalog)
                if before.productName.isEmpty { suggested.productName = draft.productName }
                if before.name.isEmpty { suggested.name = draft.name }
                if before.manufacturer.isEmpty { suggested.manufacturer = draft.manufacturer }
                if before.model.isEmpty { suggested.model = draft.model }
                if before.category == .unknown { suggested.category = draft.category }
            }
        }
        .alert("İşlem tamamlanamadı", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) { Button("Tamam") {} } message: { Text(error ?? "") }
        .navigationTitle(editing == nil ? "Yeni aksesuar" : "Düzenle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Vazgeç") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Kaydet", action: save)
                    .disabled(!draft.canSave || loading)
            }
        }
    }

    @ViewBuilder
    private var codeFooter: some View {
        let digits = SetupCodeFormatter.digits(draft.setupCode)
        if !digits.isEmpty && !draft.isCodeValid {
            Label(
                draft.ecosystem == .homeKit
                    ? "HomeKit kodu 8 haneli olmalı (ör. 123-45-678)."
                    : "Matter kodu 11 veya 21 haneli olmalı ve kontrol hanesi doğru olmalı.",
                systemImage: "exclamationmark.triangle"
            )
            .foregroundStyle(.orange)
        } else if draft.ecosystem == .homeKit {
            Text("Kurulum kimliği, QR kodu taradığınızda otomatik dolar. Elle eklenen kodlarda QR üretmek için gereklidir; genellikle etiketteki QR kodun altında yazar.")
        }
    }

    private var productFields: some View {
        Section {
            TextField("Ürün adı", text: $draft.productName, axis: .vertical)
            TextField("Üretici", text: $draft.manufacturer)
            TextField("Model", text: $draft.model)
                .autocorrectionDisabled()
                .onSubmit { draft.completeFromModel() }
            TextField("Seri numarası", text: $draft.serialNumber)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            Button("Seri numarası tara veya ekran görüntüsü seç", systemImage: "barcode.viewfinder") { scanningSerial = true }
            if draft.homeAccessoryID != nil && draft.serialNumber.isEmpty {
                Text("Apple Ev’den seri numarası alınamazsa cihazın üzerindeki S/N etiketini tara.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Button("Katalogdan ürün seç", systemImage: "magnifyingglass") { searching = true }
            Toggle("Favori", isOn: $draft.isFavorite)
        } header: {
            Text("Ürün bilgileri")
        } footer: {
            if let id = draft.matterIdentity {
                if let product = MatterCatalog.shared?.lookup(id).1 {
                    Text("Matter · " + product.name + (product.model.isEmpty ? " · Katalogda model numarası yok." : " · " + product.model))
                } else {
                    Text("Ürün katalogda yok · VID \(id.vendor) · PID \(id.product). Modeli etiketten seçebilirsin.")
                }
            } else if draft.model.isEmpty || draft.manufacturer.isEmpty {
                if draft.ecosystem == .homeKit {
                    Text("HomeKit kodu ürün adını ve modeli içermez. Apple Ev ile eşleştir veya Ekler’den model yazan etiket fotoğrafını seç.")
                } else {
                    Text("Ürün eşleştirmesi için MT: ile başlayan Matter QR kodunu tara. 11 haneli sayı ürün kimliğini içermez.")
                }
            }
        }
    }

    private func save() {
        draft.completeFromModel()
        if let id = draft.homeAccessoryID, allAccessories.contains(where: { $0.homeAccessoryID == id && $0.uuid != editing?.uuid }) {
            error = "Bu Apple Ev cihazı zaten kayıtlı."
            return
        }
        var warnings: [String] = []
        let serial = SerialReader.key(draft.serialNumber)
        if !serial.isEmpty, let match = allAccessories.first(where: {
            $0.uuid != editing?.uuid && SerialReader.key($0.effectiveSerial) == serial
        }) {
            warnings.append("Aynı seri numarası · " + match.displayName)
        }
        if let match = draft.duplicate(in: allAccessories, excluding: editing?.uuid) {
            warnings.append("Aynı kurulum kodu · " + match.displayName)
        }
        if !warnings.isEmpty {
            duplicateWarning = warnings.joined(separator: "\n")
            return
        }
        commit()
    }

    private func commit() {
        if let editing {
            draft.apply(to: editing)
        } else {
            let accessory = Accessory(name: draft.trimmedName, setupCode: draft.setupCode)
            draft.apply(to: accessory)
            modelContext.insert(accessory)
        }
        do {
            try modelContext.save()
            onSave?()
            dismiss()
        } catch {
            modelContext.rollback()
            self.error = "Aksesuar kaydedilemedi. Depolama alanını kontrol edip tekrar deneyin."
        }
    }
}
