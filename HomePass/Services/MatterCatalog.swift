import Foundation

struct MatterIdentity: Equatable {
    let vendor: Int
    let product: Int

    init?(payload: String?, code: String) {
        if let qr = payload.flatMap(MatterSetupPayload.init(payload:)),
           SetupCodeFormatter.digits(qr.manualPairingCode) == SetupCodeFormatter.digits(code) {
            vendor = qr.vendorID
            product = qr.productID
        } else {
            let digits = SetupCodeFormatter.digits(code)
            guard digits.count == 21, let first = digits.first?.wholeNumberValue,
                  (4...7).contains(first), Verhoeff.validate(digits),
                  let vid = UInt16(digits.dropFirst(10).prefix(5)),
                  let pid = UInt16(digits.dropFirst(15).prefix(5)) else { return nil }
            vendor = Int(vid)
            product = Int(pid)
        }
        guard vendor > 0 else { return nil }
    }
}

struct MatterCatalog: Decodable {
    struct Product: Decodable {
        let name: String
        let model: String
        let type: Int

        var category: AccessoryCategory {
            switch type {
            case 0x100, 0x101, 0x10c, 0x10d: .lightbulb
            case 0x10a, 0x10b: .outlet
            case 0x103, 0x104, 0x105, 0x0f: .switch
            case 0x0a: .doorLock
            case 0x0e: .bridge
            case 0x202: .windowCovering
            case 0x301: .thermostat
            case 0x2b: .fan
            case 0x2d: .airPurifier
            case 0x72: .airConditioner
            // Contact, light, motion, temperature, humidity, air, water, freeze, rain, smoke and CO.
            case 0x15, 0x106, 0x107, 0x302, 0x307, 0x74, 0x2c, 0x41, 0x43, 0x44, 0x76: .sensor
            default: .unknown
            }
        }
    }

    let vendors: [String: String]
    let models: [String: Product]

    static let shared: MatterCatalog? = {
        guard let url = Bundle.main.url(forResource: "MatterCatalog", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(MatterCatalog.self, from: data)
    }()

    func lookup(_ id: MatterIdentity) -> (String, Product?) {
        (vendors[String(id.vendor)] ?? "", models["\(id.vendor)-\(id.product)"])
    }
}

extension MatterCatalog {
    struct Entry: Hashable {
        let name: String
        let vendor: String
        let model: String
        let category: AccessoryCategory
    }

    // A model number can occur under multiple brands. Never guess between conflicting entries.
    private static let index: [String: Set<Entry>] = {
        guard let catalog = shared else { return [:] }
        var entries: [String: Set<Entry>] = [:]
        for (key, item) in catalog.models where !item.model.isEmpty {
            let vendor = catalog.vendors[String(key.prefix { $0 != "-" })] ?? ""
            let entry = Entry(name: item.name, vendor: vendor, model: item.model, category: item.category)
            entries[item.model.uppercased(), default: []].insert(entry)
        }
        // Additional HomeKit-only model from the supplied product reference.
        entries["L930", default: []].insert(Entry(name: "Tapo Smart Light Strip, Multicolor",
            vendor: "Big Field Global PTE. Ltd.", model: "L930", category: .lightbulb))
        return entries
    }()

    func identify(model: String, vendor: String) -> Entry? {
        var key = model.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if key.hasPrefix("TAPO ") { key.removeFirst(5) }
        if let region = key.range(of: #"\s*\([A-Z]{2}\)$"#, options: .regularExpression) {
            key.removeSubrange(region)
        }
        guard key.count >= 4, key.contains(where: \.isNumber), key.contains(where: \.isLetter),
              let candidates = Self.index[key] else { return nil }
        let brand = vendor.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = candidates.filter { item in
            brand.isEmpty || item.vendor.caseInsensitiveCompare(brand) == .orderedSame ||
                item.name.lowercased().hasPrefix(brand.lowercased() + " ") ||
                (item.name.hasPrefix("Tapo ") && brand.uppercased() == "TP-LINK")
        }
        return matches.count == 1 ? matches.first : nil
    }

    static let entries = index.values.flatMap { $0 }.sorted { $0.name < $1.name }
}
