import SwiftData
import Foundation
let catalog = MatterCatalog.shared!
let qr = "MT:YZ7A0EDB00KA0648G00"
var draft = AccessoryDraft(scan: SetupCodeParser.parse(qr)!)
let id = draft.matterIdentity!
precondition(id.vendor == 4488 && id.product == 257)
draft.fillProduct(id, from: catalog)
precondition(draft.name == "Tapo Mini Plug" && draft.model == "P125M" && draft.manufacturer == "TP-Link" && draft.category == .outlet)
precondition(draft.resolvedPayload == qr)
draft.name = "Oda"
draft.model = "custom"
draft.fillProduct(id, from: catalog)
precondition(draft.name == "Oda" && draft.model == "custom")
draft.serialNumber = "AB-001"
draft.attachment = Data([1,2,3])
let device = Accessory(name: "", setupCode: "")
draft.apply(to: device)
let edit = AccessoryDraft(accessory: device)
precondition(edit.attachment == draft.attachment && edit.serialNumber == draft.serialNumber)
let base = "74970112330448800257"
let long = base + String(Verhoeff.checkDigit(for: base))
let manual = AccessoryDraft(scan: SetupCodeParser.parse(SetupCodeFormatter.formatMatter(long))!)
precondition(manual.matterIdentity == id)
precondition(MatterIdentity(payload: nil, code: "34970112332") == nil)
precondition(MatterIdentity(payload: nil, code: long.dropLast() + (long.last == "9" ? "0" : "9")) == nil)
let hk = HomeKitSetupPayload(setupCode: "32549945", category: 5, setupID: "XY12").payloadString!
let light = AccessoryDraft(scan: SetupCodeParser.parse(hk)!)
precondition(light.matterIdentity == nil && light.category == .lightbulb && light.resolvedPayload == hk)
let old = #"{ "uuid":"C4A2D876-2743-4E0E-9601-5CCEDBEA1E13","name":"Lamp","setupCode":"32549945","ecosystem":"homeKit","category":5,"manufacturer":"","model":"","room":"","notes":"","isFavorite":false,"createdAt":0,"updatedAt":0 }"#
var record = try JSONDecoder().decode(BackupFile.Record.self, from: Data(old.utf8))
precondition(record.attachment == nil && record.serialNumber == nil)
record.serialNumber = draft.serialNumber
record.attachment = draft.attachment
let copy = try JSONDecoder().decode(BackupFile.Record.self, from: JSONEncoder().encode(record))
precondition(copy.attachment == draft.attachment && copy.serialNumber == draft.serialNumber)
print("OK", catalog.models.count, catalog.vendors.count)
let samples = [
    ("MT:YZ7A0EDB00KA064IJ3P0QLT401GSK10B40", "A012"),
    ("MT:YZ7A0EDB00KA064IJ3P0V14O16A40", "4660"),
    ("MT:YZ7A0EDB00KA064IJ3P088L08O0", "")
]
for (raw, serial) in samples {
    let scan = AccessoryDraft(scan: SetupCodeParser.parse(raw)!)
    precondition(scan.serialNumber == serial && scan.resolvedPayload == raw)
}
print("Serial OK")

let homeDevice = HomeDevice(id: UUID(), home: "Ev", name: "Okuma lambası", room: "Salon",
                            manufacturer: "Test", model: "A", serial: "XYZ", firmware: "1.0",
                            category: .lightbulb, reachable: false)
var linked = AccessoryDraft()
linked.link(homeDevice)
precondition(linked.canSave && linked.setupCode.isEmpty && linked.resolvedPayload == nil)
linked.attach(SetupCodeParser.parse(hk)!)
precondition(linked.name == homeDevice.name && linked.resolvedPayload == hk)
let stored = Accessory(name: "", setupCode: "")
linked.apply(to: stored)
precondition(linked.duplicate(in: [stored], excluding: stored.uuid) == nil)
precondition(linked.duplicate(in: [stored], excluding: nil)?.uuid == stored.uuid)
let snapshot = try BackupService.exportData([stored])
let decoder = JSONDecoder()
decoder.dateDecodingStrategy = .iso8601
let backup = try decoder.decode(BackupFile.self, from: snapshot)
precondition(backup.accessories.first?.homeAccessoryID == homeDevice.id)
let secret = "örn. geçici yedek 🔑"
let sealed = try ProtectedBackup.seal(snapshot, password: secret)
precondition(ProtectedBackup.isProtected(sealed) && !ProtectedBackup.isProtected(snapshot))
let decrypted = try ProtectedBackup.open(sealed, password: secret)
precondition(decrypted == snapshot)
precondition((try? ProtectedBackup.open(sealed, password: "wrong")) == nil)
var envelope = try JSONSerialization.jsonObject(with: sealed) as! [String: Any]
var bytes = Data(base64Encoded: envelope["sealed"] as! String)!
bytes[20] ^= 1
envelope["sealed"] = bytes.base64EncodedString()
let altered = try JSONSerialization.data(withJSONObject: envelope)
precondition((try? ProtectedBackup.open(altered, password: secret)) == nil)
print("Apple Home link and authenticated backup OK")

let identified = AccessoryDraft(scan: SetupCodeParser.parse(qr)!)
precondition(identified.productName == "Tapo Mini Plug" && identified.model == "P125M")
let label = LabelScan(SetupCodeParser.parse(hk)!, lines: ["Model: L930", "S/N: AB1234"])
var fromLabel = AccessoryDraft(labelScan: label)
precondition(fromLabel.model == "L930" && fromLabel.productName.contains("Light Strip"))
precondition(fromLabel.serialNumber == "AB1234" && fromLabel.resolvedPayload == hk)
fromLabel.name = "Salon"
fromLabel.fillLabel(ProductLabel(lines: ["Model: Wrong", "Product: Ignore"]))
precondition(fromLabel.name == "Salon" && fromLabel.model == "L930")
let shortCode = AccessoryDraft(scan: .matterManualCode("34970112332"))
precondition(shortCode.manufacturer.isEmpty && shortCode.productName.isEmpty)
precondition(ProductLabel.pairingCode(in: ["S/N: 32549945"]) == nil)
var homeImport = AccessoryDraft()
homeImport.link(HomeDevice(id: UUID(), home: "Ev", name: "Masa", room: "Salon", manufacturer: "TP-Link",
                           model: "P125M", serial: "", firmware: "", category: .outlet, reachable: true))
precondition(homeImport.name == "Masa" && homeImport.productName == "Tapo Mini Plug")
let existing = Accessory(name: "Masa", setupCode: identified.setupCode, setupPayload: qr, ecosystem: .matter)
var editingDraft = AccessoryDraft(accessory: existing)
editingDraft.fillProduct(editingDraft.matterIdentity!, from: catalog)
precondition(editingDraft.name == "Masa" && editingDraft.productName == "Tapo Mini Plug")
print("Product and label tests OK")
var oldHome = AccessoryDraft()
oldHome.fillLabel(ProductLabel(lines: ["Model Tapo L930(EU)", "Manufacturer: TP-Link"]))
precondition(oldHome.productName.contains("Light Strip"))
var previous = AccessoryDraft(accessory: existing)
previous.resolveProduct()
precondition(previous.model == "P125M" && previous.name == "Masa" && existing.model.isEmpty)

precondition(ProductLabel(lines: ["Model: L930 S/N: AB-012 MAC: 010203"]).serial == "AB-012")
precondition(ProductLabel(lines: ["Seri No. 00330011"]).serial == "00330011")
precondition(ProductLabel(lines: ["S/N: A123", "Serial Number: B456"]).serial.isEmpty)
precondition(ProductLabel.pairingCode(in: ["SN 32549945"]) == nil)
precondition(SerialReader.candidates(lines: ["S/N: ABC123"], barcodes: ["abc123", "00789", "S/N: XYZ789"]) == ["ABC123", "00789", "XYZ789"])
precondition(SerialReader.candidates(lines: [], barcodes: [hk, qr, "325-49-945", "34970112332", "https://example.org"]).isEmpty)
precondition(SerialReader.key(" ab-012 ") == SerialReader.key("AB-012"))
let recovery = AccessoryDraft(scan: SetupCodeParser.parse(samples[0].0)!)
let archived = Accessory(name: "Ev", setupCode: recovery.setupCode, setupPayload: samples[0].0, ecosystem: .matter)
precondition(AccessoryDraft(accessory: archived).serialNumber == "A012")
archived.serialNumber = "Manual"
precondition(AccessoryDraft(accessory: archived).serialNumber == "Manual")
print("Serial capture and recovery OK")
precondition(SerialReader.candidates(lines: [], barcodes: [samples[0].0, samples[1].0]) == ["A012", "4660"])
archived.serialNumber = nil
archived.setupCode = ""
precondition(archived.effectiveSerial.isEmpty)

let invoice = Inventory.receipt(["Tarih 21/12/2025", "TOPLAM KDV 44,80", "GENEL TOPLAM 1.234,56 TL"])
precondition(invoice.price == Decimal(string: "1234.56") && invoice.date != nil)
precondition(Inventory.amount("12.34ab") == nil && Inventory.amount("-15") == nil)
precondition(Inventory.link("javascript:test") == nil)
let box = try ModelContainer(for: Accessory.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
let destination = ModelContext(box)
let lamp = Accessory(name: "Test", setupCode: "32549945")
lamp.price = invoice.price
lamp.receipt = Data([1,2,3])
lamp.warrantyEnd = Calendar.current.date(byAdding: .day, value: 30, to: Date())
lamp.currency = "TRY"
let second = Accessory(name: "İkinci", setupCode: "325-49-945")
second.price = 1
second.currency = "EUR"
precondition(Inventory.duplicates([lamp,second]).count == 2 && lamp.warrantySoon)
precondition(Inventory.totals([lamp,second]) == ["TRY": invoice.price!, "EUR": 1])
second.archive()
precondition(second.deletionDate != nil && Inventory.duplicates([lamp,second]).isEmpty)
let inventoryData = try BackupService.exportData([lamp])
let summary = try BackupService.importData(inventoryData, into: destination)
let restored = try destination.fetch(FetchDescriptor<Accessory>())
precondition(summary.inserted == 1 && restored.first?.receipt == lamp.receipt && restored.first?.price == lamp.price)
print("Inventory and receipt backup OK")
lamp.model = "L930"
precondition(fromLabel.matchScore(for: lamp) == 1)
lamp.serialNumber = "ab1234"
precondition(fromLabel.matchScore(for: lamp) == 2)
lamp.serialNumber = "AB1235"
precondition(fromLabel.matchScore(for: lamp) == 0)

// Build 5 on-disk schema. Check lightweight migration independently of JSON restore.
enum BuildFive {
    @Model
    final class Accessory {
        var uuid: UUID = UUID()
        var name: String = ""
        /// HomeKit için "123-45-678", Matter için "1234-567-8901" biçiminde.
        var setupCode: String = ""
        /// QR kodun ham içeriği: "X-HM://..." veya "MT:...".
        var setupPayload: String?
        /// HomeKit kurulum kimliği (4 karakter), QR üretmek için gereklidir.
        var setupID: String?
        var ecosystemRaw: String = Ecosystem.homeKit.rawValue
        var categoryRaw: Int = AccessoryCategory.unknown.rawValue
        var productName: String?
        var manufacturer: String = ""
        var model: String = ""
        var homeAccessoryID: UUID?
        var homeName: String?
        var firmware: String?
        var serialNumber: String?
        @Attribute(.externalStorage) var attachment: Data?
        var room: String = ""
        var notes: String = ""
        var isFavorite: Bool = false
        var createdAt: Date = Date()
        var updatedAt: Date = Date()
        init() {}
    }
}

func checkMigration() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("test.store")
    let uuid = UUID()
    do {
        let oldStore = try ModelContainer(for: BuildFive.Accessory.self, configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
        let oldContext = ModelContext(oldStore)
        let fixture = BuildFive.Accessory()
        fixture.uuid = uuid
        fixture.name = "Önceki cihaz"
        fixture.setupCode = "325-49-945"
        fixture.attachment = Data([7,8,9])
        oldContext.insert(fixture)
        try oldContext.save()
    }
    let store = try ModelContainer(for: Accessory.self, configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
    let migratedContext = ModelContext(store)
    let saved = try migratedContext.fetch(FetchDescriptor<Accessory>())
    precondition(saved.count == 1 && saved[0].uuid == uuid && saved[0].setupCode == "325-49-945")
    precondition(saved[0].archivedAt == nil && saved[0].attachment == Data([7,8,9]))
    print("Build 5 store migration OK")
}
try checkMigration()

precondition(SerialReader.homeValue("  001-A ") == "001-A")
precondition(SerialReader.homeValue("Unknown").isEmpty && SerialReader.homeValue(nil).isEmpty)
precondition(ProductLabel(lines: [], barcodes: [hk, "SN: 00123456"]).serial == "00123456")
precondition(ProductLabel(lines: [], barcodes: ["(01)01234567890128(21)TP-004"]).serial == "TP-004")
precondition(ProductLabel(lines: [], barcodes: ["ABC123", "https://example.com/?SN:123"]).serial.isEmpty)
precondition(ProductLabel(lines: ["S/N: ABC"], barcodes: ["SN: DEF"]).serial.isEmpty)
var homeSerialDraft = AccessoryDraft()
homeSerialDraft.link(homeDevice)
precondition(homeSerialDraft.serialNumber == "XYZ")
homeSerialDraft.serialNumber = "manual"
homeSerialDraft.link(homeDevice, refresh: true)
precondition(homeSerialDraft.serialNumber == "manual")
print("Home and label serial tests OK")

let discoveryTXT = ["id":"12:34:56:78:90:ab", "sh":"FXUl3Q==", "md":"L930"]
let ad = HomeAdvertisement(setupID: "ABCD", fields: discoveryTXT)
precondition(ad?.model == "L930" && ad?.serial == "")
precondition(HomeAdvertisement(setupID: "ABCE", fields: discoveryTXT) == nil)
var extendedTXT = discoveryTXT
extendedTXT["sn"] = "1234567890AB"
precondition(HomeAdvertisement(setupID: "ABCD", fields: extendedTXT)?.serial == "")
extendedTXT["sn"] = "00123-AB"
precondition(HomeAdvertisement(setupID: "ABCD", fields: extendedTXT)?.serial == "00123-AB")
extendedTXT["serial"] = "DIFFERENT"
precondition(HomeAdvertisement(setupID: "ABCD", fields: extendedTXT)?.serial == "")
let labelBox = CGRect(x: 0, y: 20, width: 100, height: 15)
let valueBox = CGRect(x: 150, y: 21, width: 80, height: 16)
precondition(SerialReader.screenRows([("Seri Numarası", labelBox), ("8C86DD7255E9", valueBox)]) == ["8C86DD7255E9"])
precondition(SerialReader.screenRows([("Serial Number", labelBox), ("OTHER", valueBox.offsetBy(dx: 0, dy: 20))]).isEmpty)
precondition(SerialReader.screenRows([("MAC", labelBox), ("123456", valueBox)]).isEmpty)
print("HomeKit setup hash and settings screenshot checks OK")

func checkHomeRefresh() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: Accessory.self, configurations: config)
    let context = ModelContext(container)
    let photo = Data(repeating: 42, count: 8192)
    var rows: [Accessory] = []
    var devices: [HomeDevice] = []
    for n in 0..<150 {
        let row = Accessory(name: "Before", setupCode: "123-45-678")
        let id = UUID()
        row.homeAccessoryID = id
        row.attachment = photo
        row.notes = "Keep"
        if n == 0 { row.serialNumber = "manual" }
        if n == 1 { row.archivedAt = .now }
        context.insert(row)
        rows.append(row)
        devices.append(HomeDevice(id: id, home: "Home", name: "Light", room: "Room",
            manufacturer: "Test", model: "L930", serial: n == 2 ? "" : "SN-\(n)",
            firmware: "1", category: .lightbulb, reachable: true))
    }
    try context.save()
    for _ in 0..<3 {
        try context.transaction {
            HomeRefresh.apply(devices + devices, to: rows)
        }
        precondition(!context.hasChanges)
    }
    precondition(rows[0].serialNumber == "manual" && rows[1].name == "Before")
    precondition(rows[2].effectiveSerial.isEmpty && rows[3].effectiveSerial == "SN-3")
    precondition(rows.allSatisfy { $0.attachment == photo && $0.notes == "Keep" && $0.setupCode == "123-45-678" })
    precondition(tryCount(context) == 150)
}
func tryCount(_ context: ModelContext) -> Int {
    (try? context.fetchCount(FetchDescriptor<Accessory>())) ?? -1
}
try checkHomeRefresh()
print("Repeated 150-device Home refresh OK")

precondition(Accessory.brand("Big Field Global PTE. Ltd.") == "Tapo" && Accessory.brand("IKEA of Sweden") == "IKEA")
precondition(Accessory.brand("Allra Limited") == "Allra" && Accessory.brand("MULTI IR TECHNOLOGY CO., LTD") == "MULTI IR TECHNOLOGY")
precondition(Accessory.brand("Aqara") == "Aqara" && Accessory.brand("") == "")
