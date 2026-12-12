import Foundation

/// A snapshot, never a live HomeKit object. No pairing secrets are exposed by Apple Home.
struct HomeDevice: Identifiable {
    let id: UUID
    let home: String
    let name: String
    let room: String
    let manufacturer: String
    let model: String
    let serial: String
    let firmware: String
    let category: AccessoryCategory
    let reachable: Bool
    var battery: Int? = nil
}

extension AccessoryDraft {
    mutating func link(_ device: HomeDevice, refresh: Bool = false) {
        homeAccessoryID = device.id
        homeName = device.home
        online = device.reachable
        checkedAt = .now
        batteryLevel = device.battery
        firmware = device.firmware
        if trimmedName.isEmpty || name == category.displayName || refresh { name = device.name }
        if room.isEmpty || refresh { room = device.room }
        if manufacturer.isEmpty || (refresh && !device.manufacturer.isEmpty) { manufacturer = device.manufacturer }
        if refresh && !device.model.isEmpty && device.model != model { productName = "" }
        if model.isEmpty || (refresh && !device.model.isEmpty) { model = device.model }
        if serialNumber.isEmpty || (refresh && !device.serial.isEmpty) { serialNumber = device.serial }
        completeFromModel()
        // The category is encoded in HomeKit QR data. Never change it when linking.
        if category == .unknown && setupPayload == nil { category = device.category }
    }

    mutating func attach(_ scan: ScanResult) {
        let incoming = AccessoryDraft(scan: scan)
        setupCode = incoming.setupCode
        setupPayload = incoming.setupPayload
        setupID = incoming.setupID
        ecosystem = incoming.ecosystem
        if incoming.ecosystem == .homeKit && incoming.setupPayload != nil { category = incoming.category }
        if serialNumber.isEmpty { serialNumber = incoming.serialNumber }
        if let id = matterIdentity, let catalog = MatterCatalog.shared { fillProduct(id, from: catalog) }
    }

    func duplicate(in items: [Accessory], excluding uuid: UUID?) -> Accessory? {
        let digits = SetupCodeFormatter.digits(setupCode)
        return items.first {
            $0.uuid != uuid && $0.ecosystem == ecosystem && !digits.isEmpty &&
            SetupCodeFormatter.digits($0.setupCode) == digits
        }
    }
}
