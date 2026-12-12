import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Yedek dosyasının biçimi. Alan adları değiştirilmemeli; eski yedeklerin
/// okunabilmesi için yeni alanlar isteğe bağlı eklenmelidir.
struct BackupFile: Codable {
    var formatVersion: Int = 1
    var exportedAt: Date
    var accessories: [Record]

    struct Record: Codable {
        var uuid: UUID
        var name: String
        var setupCode: String
        var setupPayload: String?
        var setupID: String?
        var ecosystem: String
        var category: Int
        var productName: String?
        var manufacturer: String
        var model: String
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
        var devicePhoto: Data?
        var receipt: Data?
        var batteryDate: Date?
        var batteryLevel: Int?
        var online: Bool?
        var checkedAt: Date?
        var serialNumber: String?
        var attachment: Data?
        var room: String
        var notes: String
        var isFavorite: Bool
        var createdAt: Date
        var updatedAt: Date
    }
}

enum BackupService {
    struct ImportSummary {
        var inserted = 0
        var updated = 0
        var skipped = 0
    }

    enum BackupError: LocalizedError {
        case unsupportedVersion(Int)

        var errorDescription: String? {
            switch self {
            case .unsupportedVersion(let version):
                "Bu yedek dosyası daha yeni bir sürümle oluşturulmuş (biçim \(version))."
            }
        }
    }

    static func exportData(_ accessories: [Accessory]) throws -> Data {
        let file = BackupFile(
            exportedAt: Date(),
            accessories: accessories.map { a in
                BackupFile.Record(
                    uuid: a.uuid, name: a.name, setupCode: a.setupCode,
                    setupPayload: a.setupPayload, setupID: a.setupID,
                    ecosystem: a.ecosystemRaw, category: a.categoryRaw,
                    productName: a.productName, manufacturer: a.manufacturer, model: a.model,
                    homeAccessoryID: a.homeAccessoryID,
                    homeName: a.homeName, firmware: a.firmware,
                    archivedAt: a.archivedAt,
                    lifeStage: a.lifeStage,
                    moveStage: a.moveStage,
                    network: a.network,
                    bridge: a.bridge,
                    macAddress: a.macAddress,
                    ipAddress: a.ipAddress,
                    storeName: a.storeName,
                    purchaseDate: a.purchaseDate,
                    price: a.price,
                    currency: a.currency,
                    warrantyEnd: a.warrantyEnd,
                    maintenanceDate: a.maintenanceDate,
                    manualURL: a.manualURL,
                    serviceLog: a.serviceLog,
                    devicePhoto: a.devicePhoto,
                    receipt: a.receipt,
                    batteryDate: a.batteryDate,
                    batteryLevel: a.batteryLevel,
                    online: a.online,
                    checkedAt: a.checkedAt,
                    serialNumber: a.serialNumber, attachment: a.attachment, room: a.room,
                    notes: a.notes, isFavorite: a.isFavorite,
                    createdAt: a.createdAt, updatedAt: a.updatedAt
                )
            }
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(file)
    }

    /// Yedeği mevcut verilerle birleştirir: aynı kimlikli kayıt varsa daha yeni olan kazanır.
    static func importData(_ data: Data, into context: ModelContext) throws -> ImportSummary {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let file = try decoder.decode(BackupFile.self, from: data)
        guard file.formatVersion <= 1 else { throw BackupError.unsupportedVersion(file.formatVersion) }

        let existing = try context.fetch(FetchDescriptor<Accessory>())
        var byID: [UUID: Accessory] = [:]
        for accessory in existing { byID[accessory.uuid] = accessory }

        var summary = ImportSummary()
        for record in file.accessories {
            if let accessory = byID[record.uuid] {
                guard record.updatedAt > accessory.updatedAt else {
                    summary.skipped += 1
                    continue
                }
                apply(record, to: accessory)
                summary.updated += 1
            } else {
                let accessory = Accessory(uuid: record.uuid, name: record.name, setupCode: record.setupCode)
                apply(record, to: accessory)
                context.insert(accessory)
                byID[record.uuid] = accessory
                summary.inserted += 1
            }
        }
        try context.save()
        return summary
    }

    private static func apply(_ record: BackupFile.Record, to accessory: Accessory) {
        accessory.name = record.name
        accessory.setupCode = record.setupCode
        accessory.setupPayload = record.setupPayload
        accessory.setupID = record.setupID
        accessory.ecosystemRaw = record.ecosystem
        accessory.categoryRaw = record.category
        accessory.productName = record.productName
        accessory.manufacturer = record.manufacturer
        accessory.model = record.model
        accessory.archivedAt = record.archivedAt
        accessory.lifeStage = record.lifeStage
        accessory.moveStage = record.moveStage
        accessory.network = record.network
        accessory.bridge = record.bridge
        accessory.macAddress = record.macAddress
        accessory.ipAddress = record.ipAddress
        accessory.storeName = record.storeName
        accessory.purchaseDate = record.purchaseDate
        accessory.price = record.price
        accessory.currency = record.currency
        accessory.warrantyEnd = record.warrantyEnd
        accessory.maintenanceDate = record.maintenanceDate
        accessory.manualURL = record.manualURL
        accessory.serviceLog = record.serviceLog
        accessory.devicePhoto = record.devicePhoto
        accessory.receipt = record.receipt
        accessory.batteryDate = record.batteryDate
        accessory.batteryLevel = record.batteryLevel
        accessory.online = record.online
        accessory.checkedAt = record.checkedAt
        accessory.serialNumber = record.serialNumber
        accessory.homeAccessoryID = record.homeAccessoryID
        accessory.homeName = record.homeName
        accessory.firmware = record.firmware
        accessory.attachment = record.attachment
        accessory.room = record.room
        accessory.notes = record.notes
        accessory.isFavorite = record.isFavorite
        accessory.createdAt = record.createdAt
        accessory.updatedAt = record.updatedAt
    }

    static var defaultFileName: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return "HomePass-Yedek-\(formatter.string(from: Date()))"
    }
}

/// `fileExporter` için JSON belge sarmalayıcısı.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
