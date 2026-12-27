import SwiftUI
import SwiftData
import PhotosUI
import Vision

private struct InventoryDraft {
    var stage: String
    var network: String
    var bridge: String
    var mac: String
    var ip: String
    var manual: String
    var shop: String
    var price: String
    var currency: String
    var purchase: Date?
    var warranty: Date?
    var service: Date?
    var battery: Date?
    var log: String
    var photo: Data?
    var receipt: Data?

    init(_ a: Accessory) {
        stage = a.lifeStage ?? Inventory.stages[0]
        network = a.network ?? Inventory.links[0]
        bridge = a.bridge ?? ""
        mac = a.macAddress ?? ""
        ip = a.ipAddress ?? ""
        manual = a.manualURL ?? ""
        shop = a.storeName ?? ""
        price = a.price.map { NSDecimalNumber(decimal: $0).stringValue } ?? ""
        currency = a.currency ?? "TRY"
        purchase = a.purchaseDate
        warranty = a.warrantyEnd
        service = a.maintenanceDate
        battery = a.batteryDate
        log = a.serviceLog ?? ""
        photo = a.devicePhoto
        receipt = a.receipt
    }
    mutating func apply(to a: Accessory) {
        a.lifeStage = stage
        a.network = network
        a.bridge = bridge
        a.macAddress = mac
        a.ipAddress = ip
        a.manualURL = manual
        a.storeName = shop
        a.price = Inventory.amount(price)
        a.currency = currency
        a.purchaseDate = purchase
        a.warrantyEnd = warranty
        a.maintenanceDate = service
        a.batteryDate = battery
        a.serviceLog = log
        a.devicePhoto = photo
        a.receipt = receipt
        a.updatedAt = .now
    }
}

struct InventoryEditor: View {
    let item: Accessory
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: InventoryDraft
    @State private var photo: PhotosPickerItem?
    @State private var receipt: PhotosPickerItem?
    @State private var busy = false
    @State private var error = ""
    @State private var suggestion = ""
    @State private var note = ""

    init(item: Accessory) {
        self.item = item
        _draft = State(initialValue: InventoryDraft(item))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Cihaz") {
                    Picker("Durum", selection: $draft.stage) {
                        ForEach(Inventory.stages, id: \.self) { Text($0) }
                    }
                    picture("Ürün fotoğrafı", $photo, $draft.photo)
                }
                purchase
                Section("Bakım ve servis") {
                    date("Son pil değişimi", $draft.battery)
                    date("Sonraki bakım", $draft.service)
                    TextField("Servis notu ekle", text: $note, axis: .vertical)
                    if !draft.log.isEmpty { Text(draft.log).font(.callout) }
                }
                Section("Bağlantı") {
                    Picker("Ağ", selection: $draft.network) {
                        ForEach(Inventory.links, id: \.self) { Text($0) }
                    }
                    TextField("Köprü veya hub adı", text: $draft.bridge)
                    TextField("MAC adresi", text: $draft.mac)
                    TextField("IP adresi", text: $draft.ip)
                    TextField("Kılavuz bağlantısı (https)", text: $draft.manual).keyboardType(.URL)
                }.autocorrectionDisabled().textInputAutocapitalization(.never)
            }
            .disabled(busy)
            .overlay { if busy { ProgressView().padding().vaultGlass() } }
            .navigationTitle("Envanter bilgileri").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Kaydet", action: save).disabled(busy) }
            }
            .onChange(of: photo) { _, pick in if let pick { Task { await load(pick, invoice: false) } } }
            .onChange(of: receipt) { _, pick in if let pick { Task { await load(pick, invoice: true) } } }
            .alert("Kontrol et", isPresented: Binding(get: { !error.isEmpty }, set: { if !$0 { error = "" } })) {
                Button("Tamam") {}
            } message: { Text(error) }
        }
    }

    private var purchase: some View {
        Section("Satın alma ve garanti") {
            picture("Fatura fotoğrafı", $receipt, $draft.receipt)
            if !suggestion.isEmpty { Text(suggestion).font(.footnote).foregroundStyle(.secondary) }
            TextField("Mağaza", text: $draft.shop)
            HStack {
                TextField("Fiyat", text: $draft.price).keyboardType(.decimalPad)
                Picker("Para birimi", selection: $draft.currency) {
                    ForEach(["TRY","EUR","USD","GBP","CHF","CAD","AUD","AED"], id: \.self) { Text($0) }
                }.labelsHidden().accessibilityLabel("Para birimi")
            }
            date("Satın alma", $draft.purchase)
            if let purchase = draft.purchase {
                Menu("Garantiyi hesapla", systemImage: "calendar.badge.plus") {
                    ForEach([6,12,18,24,36,48,60], id: \.self) { months in
                        Button("\(months) ay") { draft.warranty = Calendar.current.date(byAdding: .month, value: months, to: purchase) }
                    }
                }
            }
            date("Garanti bitişi", $draft.warranty)
        }
    }

    @ViewBuilder private func picture(_ title: String, _ selection: Binding<PhotosPickerItem?>, _ image: Binding<Data?>) -> some View {
        if let data = image.wrappedValue, let ui = UIImage(data: data) {
            Image(uiImage: ui).resizable().scaledToFit().frame(maxHeight: 140)
            Button("Kaldır", role: .destructive) { image.wrappedValue = nil; selection.wrappedValue = nil }
        }
        PhotosPicker(selection: selection, matching: .images) { Label(title, systemImage: "photo") }
    }

    @ViewBuilder private func date(_ title: String, _ value: Binding<Date?>) -> some View {
        if let current = value.wrappedValue {
            HStack {
                DatePicker(title, selection: Binding(get: { value.wrappedValue ?? current }, set: { value.wrappedValue = $0 }), displayedComponents: .date)
                Button("Kaldır", systemImage: "minus.circle") { value.wrappedValue = nil }
                    .labelStyle(.iconOnly).buttonStyle(.borderless)
            }
        } else { Button(title, systemImage: "plus.circle") { value.wrappedValue = .now } }
    }

    @MainActor private func load(_ pick: PhotosPickerItem, invoice: Bool) async {
        busy = true
        defer { busy = false }
        guard let data = try? await pick.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
            error = "Fotoğraf açılamadı."; return
        }
        if !invoice {
            guard let ready = await ProductPicture.prepare(image) else { error = "Fotoğraf açılamadı."; return }
            draft.photo = ready.cut ?? ready.plain
            return
        }
        guard let thumb = await image.byPreparingThumbnail(ofSize: CGSize(width: 2000, height: 2000)),
              let jpeg = thumb.jpegData(compressionQuality: 0.87) else { error = "Fotoğraf açılamadı."; return }
        draft.receipt = jpeg
        let lines = await Task.detached {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            try? VNImageRequestHandler(data: jpeg).perform([request])
            return request.results?.compactMap { $0.topCandidates(1).first?.string } ?? []
        }.value
        let result = Inventory.receipt(lines)
        if draft.price.isEmpty, let price = result.price { draft.price = NSDecimalNumber(decimal: price).stringValue }
        if draft.purchase == nil { draft.purchase = result.date }
        suggestion = "Okunabilen tarih ve fiş toplamı boş alanlara öneri olarak eklenir. Cihaz fiyatını ve para birimini kontrol et."
    }

    private func save() {
        if !draft.price.isEmpty && Inventory.amount(draft.price) == nil { error = "Fiyatı binlik ayırıcı olmadan gir."; return }
        if let start = draft.purchase, let end = draft.warranty, Calendar.current.compare(end, to: start, toGranularity: .day) == .orderedAscending {
            error = "Garanti bitişi satın almadan önce olamaz."; return
        }
        if !draft.manual.isEmpty && Inventory.link(draft.manual) == nil { error = "Geçerli bir https bağlantısı gir."; return }
        var saved = draft
        if !note.isEmpty { saved.log = Date.now.formatted(date: .abbreviated, time: .omitted) + " · " + note + "\n" + draft.log }
        saved.apply(to: item)
        do { try context.save(); dismiss() }
        catch { context.rollback(); self.error = "Kaydedilemedi." }
    }
}

struct InventoryPanel: View {
    let item: Accessory
    @State private var editing = false
    @State private var showingReceipt = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Envanter").font(.headline)
                Spacer()
                Button(isEmpty ? "Ekle" : "Düzenle", systemImage: isEmpty ? "plus" : "slider.horizontal.3") { editing = true }
            }
            if isEmpty {
                Text("Fiyat, garanti, fatura ve bakım bilgilerini burada saklayabilirsin.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            line("Durum", item.lifeStage == Inventory.stages.first ? nil : item.lifeStage)
            if let date = item.checkedAt {
                LabeledContent(item.online == true ? "Erişilebilir" : "Çevrimdışı", value: date.formatted(date: .abbreviated, time: .shortened))
                if let level = item.batteryLevel { LabeledContent("Pil", value: "%\(level)") }
            }
            if let price = item.price { LabeledContent("Fiyat", value: price.formatted(.currency(code: item.currency ?? "TRY"))) }
            line("Mağaza", item.storeName)
            line("Satın alma", item.purchaseDate?.formatted(date: .abbreviated, time: .omitted))
            line("Garanti bitişi", item.warrantyEnd?.formatted(date: .abbreviated, time: .omitted))
            line("Son pil değişimi", item.batteryDate?.formatted(date: .abbreviated, time: .omitted))
            line("Sonraki bakım", item.maintenanceDate?.formatted(date: .abbreviated, time: .omitted))
            line("Ağ", item.network == Inventory.links.first ? nil : item.network)
            line("IP", item.ipAddress)
            line("MAC", item.macAddress)
            if let bridge = item.bridge, !bridge.isEmpty {
                NavigationLink {
                    InventoryGroup(title: bridge) { $0.bridge == bridge && $0.homeName == item.homeName }
                } label: { Label(bridge, systemImage: "network") }
            }
            if let url = Inventory.link(item.manualURL ?? "") { Link("Kılavuzu aç", destination: url) }
            if let log = item.serviceLog, !log.isEmpty { Text(log).font(.callout) }
            if item.receipt != nil {
                Button("Faturayı görüntüle", systemImage: "doc.text") { showingReceipt = true }
            }
        }
        .sheet(isPresented: $editing) { InventoryEditor(item: item) }
        .sheet(isPresented: $showingReceipt) {
            NavigationStack {
                if let data = item.receipt, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFit().toolbar { Button("Bitti") { showingReceipt = false } }
                }
            }
        }
    }

    private var isEmpty: Bool {
        let texts = [item.storeName, item.ipAddress, item.macAddress, item.bridge, item.manualURL, item.serviceLog,
                     item.lifeStage == Inventory.stages.first ? nil : item.lifeStage,
                     item.network == Inventory.links.first ? nil : item.network]
        return texts.allSatisfy { ($0 ?? "").isEmpty } && item.price == nil && item.receipt == nil && item.checkedAt == nil
            && [item.purchaseDate, item.warrantyEnd, item.batteryDate, item.maintenanceDate].allSatisfy { $0 == nil }
    }

    @ViewBuilder private func line(_ title: String, _ value: String?) -> some View {
        if let value, !value.isEmpty { LabeledContent(title, value: value) }
    }
}
