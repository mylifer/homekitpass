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
            case 0x15, 0x106, 0x107, 0x302, 0x307, 0x74: .sensor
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
