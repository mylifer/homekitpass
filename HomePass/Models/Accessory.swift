import Foundation
import SwiftData

/// Kayıtlı bir akıllı ev aksesuarı ve kurulum bilgileri.
///
/// CloudKit senkronizasyonu ile uyumlu olması için tüm özelliklerin varsayılan
/// değeri vardır ve benzersizlik kısıtı (`@Attribute(.unique)`) kullanılmaz.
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
    var archivedAt: Date?
    var lifeStage: String?
    var moveStage: String?
    var network: String?
    var bridge: String?
    var macAddress: String?
    var ipAddress: String?
    var storeName: String?
    var purchaseDate: Date?
    var price: Decimal?
    var currency: String?
    var warrantyEnd: Date?
    var maintenanceDate: Date?
    var manualURL: String?
    var serviceLog: String?
    @Attribute(.externalStorage) var devicePhoto: Data?
    @Attribute(.externalStorage) var receipt: Data?
    var batteryDate: Date?
    var batteryLevel: Int?
    var online: Bool?
    var checkedAt: Date?
    var serialNumber: String?
    @Attribute(.externalStorage) var attachment: Data?
    var room: String = ""
    var notes: String = ""
    var isFavorite: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(
        uuid: UUID = UUID(),
        name: String,
        setupCode: String,
        setupPayload: String? = nil,
        setupID: String? = nil,
        ecosystem: Ecosystem = .homeKit,
        category: AccessoryCategory = .unknown,
        manufacturer: String = "",
        model: String = "",
        room: String = "",
        notes: String = "",
        isFavorite: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.uuid = uuid
        self.name = name
        self.setupCode = setupCode
        self.setupPayload = setupPayload
        self.setupID = setupID
        self.ecosystemRaw = ecosystem.rawValue
        self.categoryRaw = category.rawValue
        self.manufacturer = manufacturer
        self.model = model
        self.room = room
        self.notes = notes
        self.isFavorite = isFavorite
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var ecosystem: Ecosystem {
        get { Ecosystem(rawValue: ecosystemRaw) ?? .homeKit }
        set { ecosystemRaw = newValue.rawValue }
    }

    var category: AccessoryCategory {
        get { AccessoryCategory(rawValue: categoryRaw) ?? .unknown }
        set { categoryRaw = newValue.rawValue }
    }

    var displayName: String {
        name.isEmpty ? "İsimsiz aksesuar" : name
    }
}

enum Ecosystem: String, CaseIterable, Identifiable, Codable {
    case homeKit
    case matter

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .homeKit: "HomeKit"
        case .matter: "Matter"
        }
    }
}
