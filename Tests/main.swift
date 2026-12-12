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
