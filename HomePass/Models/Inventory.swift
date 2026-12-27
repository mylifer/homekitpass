import Foundation

enum Inventory {
    static let stages = ["Kullanımda", "Depoda", "Arızalı", "Serviste", "Satıldı", "Emekli"]
    static let moving = ["Hazırlanacak", "Söküldü", "Paketlendi", "Kuruldu", "Eksik"]
    static let links = ["Belirtilmedi", "Wi-Fi", "Thread", "Bluetooth", "Zigbee", "Ethernet", "Diğer"]

    static func totals(_ items: [Accessory]) -> [String: Decimal] {
        items.reduce(into: [:]) { result, item in
            if item.archivedAt == nil, let price = item.price {
                result[item.currency ?? "TRY", default: 0] += price
            }
        }
    }

    static func duplicates(_ items: [Accessory]) -> Set<UUID> {
        var seen = [String: UUID]()
        var ids = Set<UUID>()
        for item in items where item.archivedAt == nil {
            let pin = SetupCodeFormatter.digits(item.setupCode)
            let serial = SerialReader.key(item.effectiveSerial)
            let keys = [pin.isEmpty ? "" : item.ecosystemRaw + pin, serial.isEmpty ? "" : "sn-" + serial]
            for key in keys where !key.isEmpty {
                if let other = seen[key] { ids.insert(other); ids.insert(item.uuid) }
                seen[key] = item.uuid
            }
        }
        return ids
    }
}

extension Accessory {
    var roomTitle: String {
        let label = [homeName ?? "", room].filter { !$0.isEmpty }.joined(separator: " · ")
        return label.isEmpty ? "Oda seçilmemiş" : label
    }

    // The catalogue lists legal company names. This is what people call the brand.
    var brand: String { Self.brand(manufacturer) }

    static func brand(_ manufacturer: String) -> String {
        let known = ["Big Field Global": "Tapo", "IKEA of Sweden": "IKEA", "Hangzhou Ezviz": "EZVIZ",
                     "Anker Innovations": "Anker", "GE Lighting": "GE Lighting", "Bosch / Siemens": "Bosch / Siemens"]
        if let match = known.first(where: { manufacturer.lowercased().hasPrefix($0.key.lowercased()) }) { return match.value }
        var name = manufacturer
        while let end = name.range(of: #"[\s,]+(co|ltd|limited|inc|llc|gmbh|corp|corporation|company|ab|as|pte)\.?,?$"#, options: [.regularExpression, .caseInsensitive]) {
            name.removeSubrange(end)
        }
        return name
    }

    // Records saved before a product type was known still get the right picture.
    var kind: AccessoryCategory {
        guard category == .unknown else { return category }
        return MatterCatalog.shared?.identify(model: model, vendor: manufacturer)?.category ?? .unknown
    }

    var symbolName: String {
        let words = (name + " " + (productName ?? "")).lowercased(with: Locale(identifier: "tr_TR"))
        let water = ["water", "leak", "flood", "sızıntı", "su sens", "su kaçağ"].contains { words.contains($0) }
        return kind == .sensor && water ? "drop" : kind.symbolName
    }

    func daysUntil(_ date: Date?, from now: Date = .now) -> Int? {
        guard let date else { return nil }
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day
    }

    var warrantySoon: Bool { (0...30).contains(daysUntil(warrantyEnd) ?? -1) }
    var maintenanceSoon: Bool { (daysUntil(maintenanceDate) ?? Int.max) <= 7 }
    var deletionDate: Date? { archivedAt.flatMap { Calendar.current.date(byAdding: .day, value: 30, to: $0) } }

    // Digits alone also find a code by any part of it, ignoring its dashes.
    func matches(_ query: String) -> Bool {
        let digits = SetupCodeFormatter.digits(query)
        if !digits.isEmpty && digits == query && SetupCodeFormatter.digits(setupCode).contains(digits) { return true }
        let fields: [String] = [homeName ?? "", name, productName ?? "", room, manufacturer, model, effectiveSerial, setupCode, network ?? "", bridge ?? "", storeName ?? "", macAddress ?? "", ipAddress ?? "", lifeStage ?? "", notes, category.displayName]
        return fields.contains { $0.localizedStandardContains(query) }
    }

    func archive() {
        archivedAt = .now
        updatedAt = .now
    }
}

extension Inventory {
    static func amount(_ value: String) -> Decimal? {
        guard value.range(of: #"^[0-9]{1,12}([.,][0-9]{1,2})?$"#, options: .regularExpression) != nil else { return nil }
        return Decimal(string: value.replacingOccurrences(of: ",", with: "."), locale: Locale(identifier: "en_US_POSIX"))
    }

    static func link(_ text: String) -> URL? {
        guard let url = URL(string: text), url.scheme == "https", url.host != nil else { return nil }
        return url
    }

    static func receipt(_ lines: [String]) -> (price: Decimal?, date: Date?) {
        var price: Decimal?
        var date: Date?
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "dd.MM.yyyy"
        for line in lines {
            if date == nil, let range = line.range(of: #"\b\d{2}[./-]\d{2}[./-]\d{4}\b"#, options: .regularExpression) {
                date = parser.date(from: String(line[range]).replacingOccurrences(of: "/", with: ".").replacingOccurrences(of: "-", with: "."))
            }
            if line.range(of: #"(?i)^\s*(genel\s+)?(toplam|total)\b(?!\s*(kdv|vergi))"#, options: .regularExpression) != nil,
               let range = line.range(of: #"[0-9][0-9.,]*[.,][0-9]{2}(?=\s*(TL|₺|TRY|EUR|USD)?\s*$)"#, options: .regularExpression) {
                let raw = String(line[range])
                price = amount(raw.dropLast(3).filter(\.isNumber) + "." + raw.suffix(2))
            }
        }
        return (price,date)
    }
}

extension AccessoryDraft {
    // A shared model is only a hint. A conflicting serial rules out the suggestion.
    func matchScore(for candidate: Accessory) -> Int {
        let incoming = SerialReader.key(serialNumber)
        let other = SerialReader.key(candidate.effectiveSerial)
        if !incoming.isEmpty && !other.isEmpty { return incoming == other ? 2 : 0 }
        let product = SerialReader.key(model)
        guard !product.isEmpty, product == SerialReader.key(candidate.model) else { return 0 }
        return 1
    }
}
