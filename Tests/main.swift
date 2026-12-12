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
