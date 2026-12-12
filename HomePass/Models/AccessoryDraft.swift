import Foundation

/// Ekleme/düzenleme formunda kullanılan, henüz kaydedilmemiş aksesuar verisi.
struct AccessoryDraft {
    var name = ""
    var setupCode = ""
    var setupPayload: String?
    var setupID = ""
    var ecosystem: Ecosystem = .homeKit
    var category: AccessoryCategory = .unknown
    var productName = ""
    var manufacturer = ""
    var model = ""
    var homeAccessoryID: UUID?
    var homeName: String?
    var online: Bool?
    var checkedAt: Date?
    var batteryLevel: Int?
    var firmware: String?
    var serialNumber = ""
    var attachment: Data?
    var room = ""
    var notes = ""
    var isFavorite = false

    init() {}

    init(accessory: Accessory) {
        name = accessory.name
        setupCode = accessory.setupCode
        setupPayload = accessory.setupPayload
        setupID = accessory.setupID ?? ""
        ecosystem = accessory.ecosystem
        category = accessory.category
        productName = accessory.productName ?? ""
        manufacturer = accessory.manufacturer
        model = accessory.model
        serialNumber = accessory.effectiveSerial
        homeAccessoryID = accessory.homeAccessoryID
        homeName = accessory.homeName
        online = accessory.online
        checkedAt = accessory.checkedAt
        batteryLevel = accessory.batteryLevel
        firmware = accessory.firmware
        attachment = accessory.attachment
        room = accessory.room
        notes = accessory.notes
        isFavorite = accessory.isFavorite
    }

    init(scan: ScanResult) {
        switch scan {
        case let .homeKitPayload(payload, raw):
            ecosystem = .homeKit
            setupCode = payload.formattedSetupCode
            setupPayload = raw
            setupID = payload.setupID ?? ""
            category = AccessoryCategory(rawValue: payload.category) ?? .unknown
        case let .matterPayload(payload, raw):
            ecosystem = .matter
            setupCode = payload.manualPairingCode
            serialNumber = payload.serialNumber ?? ""
            setupPayload = raw
        case let .homeKitCode(code):
            ecosystem = .homeKit
            setupCode = code
        case let .matterManualCode(code):
            ecosystem = .matter
            setupCode = code
        }
        if let id = matterIdentity, let catalog = MatterCatalog.shared { fillProduct(id, from: catalog) }
        if name.isEmpty && category != .unknown {
            name = category.displayName
        }
    }

    var matterIdentity: MatterIdentity? {
        guard ecosystem == .matter else { return nil }
        return MatterIdentity(payload: setupPayload, code: setupCode)
    }

    mutating func fillProduct(_ id: MatterIdentity, from catalog: MatterCatalog) {
        let (vendor, product) = catalog.lookup(id)
        if manufacturer.isEmpty { manufacturer = vendor }
        guard let product else { return }
        if productName.isEmpty { productName = product.name }
        if trimmedName.isEmpty || name == category.displayName { name = product.name }
        if model.isEmpty { model = product.model }
        if category == .unknown { category = product.category }
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var isCodeValid: Bool { SetupCodeFormatter.isValid(setupCode, for: ecosystem) }

    var canSave: Bool { !trimmedName.isEmpty && (isCodeValid || (setupCode.isEmpty && homeAccessoryID != nil)) }

    /// Alanlarla tutarlı QR içeriğini döndürür. Taranan içerik alanlarla hâlâ
    /// uyuşuyorsa korunur; HomeKit için gerekirse yeniden üretilir.
    var resolvedPayload: String? {
        switch ecosystem {
        case .homeKit:
            let existing = setupPayload.flatMap(HomeKitSetupPayload.init(payload:))
            let id = setupID.trimmingCharacters(in: .whitespaces).uppercased()
            let digits = SetupCodeFormatter.digits(setupCode)
            if let existing, existing.setupCode == digits,
               existing.category == category.rawValue, (existing.setupID ?? "") == id {
                return setupPayload
            }
            let generated = HomeKitSetupPayload(
                setupCode: digits,
                category: category.rawValue,
                flags: existing?.flags ?? HomeKitSetupPayload.defaultFlags,
                setupID: id
            )
            return isCodeValid ? generated.payloadString : nil
        case .matter:
            guard let payload = setupPayload.flatMap(MatterSetupPayload.init(payload:)) else { return nil }
            let matches = SetupCodeFormatter.digits(payload.manualPairingCode) == SetupCodeFormatter.digits(setupCode)
            return matches ? setupPayload : nil
        }
    }

    func apply(to accessory: Accessory) {
        accessory.name = trimmedName
        accessory.setupCode = SetupCodeFormatter.format(setupCode, for: ecosystem)
        accessory.setupPayload = resolvedPayload
        let id = setupID.trimmingCharacters(in: .whitespaces).uppercased()
        accessory.setupID = ecosystem == .homeKit && !id.isEmpty ? id : nil
        accessory.ecosystem = ecosystem
        accessory.category = category
        accessory.productName = productName.trimmingCharacters(in: .whitespacesAndNewlines)
        accessory.manufacturer = manufacturer.trimmingCharacters(in: .whitespacesAndNewlines)
        accessory.model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        accessory.serialNumber = serialNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        accessory.homeAccessoryID = homeAccessoryID
        accessory.homeName = homeName
        accessory.online = homeAccessoryID == nil ? nil : online
        accessory.checkedAt = homeAccessoryID == nil ? nil : checkedAt
        accessory.batteryLevel = homeAccessoryID == nil ? nil : batteryLevel
        accessory.firmware = firmware
        accessory.attachment = attachment
        accessory.room = room.trimmingCharacters(in: .whitespacesAndNewlines)
        accessory.notes = notes
        accessory.isFavorite = isFavorite
        accessory.updatedAt = Date()
    }
}

extension Accessory {
    var effectiveSerial: String {
        if let serialNumber, !SerialReader.key(serialNumber).isEmpty { return serialNumber }
        guard ecosystem == .matter, let setupPayload, let payload = MatterSetupPayload(payload: setupPayload),
              SetupCodeFormatter.digits(payload.manualPairingCode) == SetupCodeFormatter.digits(setupCode)
        else { return "" }
        return payload.serialNumber ?? ""
    }
}
