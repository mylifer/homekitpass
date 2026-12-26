import Foundation

/// A snapshot, never a live HomeKit object. No pairing secrets are exposed by Apple Home.
struct HomeDevice: Identifiable {
    let id: UUID
    let home: String
    let name: String
    let room: String
    let manufacturer: String
    let model: String
    var serial: String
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
        if serialNumber.isEmpty { serialNumber = device.serial }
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

enum HomeRefresh {
    // Match a fixed snapshot before updating SwiftData. Never fault in photos or receipts.
    static func apply(_ devices: [HomeDevice], to items: [Accessory]) {
        var links = [UUID: Accessory]()
        for item in items where item.archivedAt == nil {
            if let id = item.homeAccessoryID, links[id] == nil { links[id] = item }
        }
        for device in devices {
            guard let item = links.removeValue(forKey: device.id) else { continue }
            var draft = AccessoryDraft()
            draft.manufacturer = item.manufacturer
            draft.model = item.model
            draft.productName = item.productName ?? ""
            draft.link(device, refresh: true)
            if !device.name.isEmpty && item.name != device.name { item.name = device.name }
            if item.homeName != device.home { item.homeName = device.home }
            if item.room != device.room { item.room = device.room }
            if !device.firmware.isEmpty && item.firmware != device.firmware { item.firmware = device.firmware }
            if item.online != device.reachable { item.online = device.reachable }
            if let percent = device.battery, item.batteryLevel != percent { item.batteryLevel = percent }
            if !device.serial.isEmpty && item.effectiveSerial.isEmpty { item.serialNumber = device.serial }
            if item.model != draft.model { item.model = draft.model }
            if (item.productName ?? "") != draft.productName { item.productName = draft.productName }
            if item.manufacturer != draft.manufacturer { item.manufacturer = draft.manufacturer }
            item.checkedAt = draft.checkedAt
            item.updatedAt = .now
        }
    }
}
