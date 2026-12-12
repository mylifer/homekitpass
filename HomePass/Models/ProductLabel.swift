import Foundation

/// Keep only explicit product fields from the label. Never use a PIN or setup ID as a model.
struct ProductLabel: Equatable {
    var name = ""
    var manufacturer = ""
    var model = ""
    var serial = ""

    init() {}

    init(lines: [String]) {
        for line in lines.flatMap({ $0.components(separatedBy: .newlines) }) {
            let parts = line.split(maxSplits: 1, whereSeparator: { $0 == ":" || $0 == "：" })
            guard parts.count == 2 else { continue }
            let key = parts[0].trimmingCharacters(in: .whitespaces).lowercased()
            let value = parts[1].trimmingCharacters(in: .whitespaces)
            guard !value.isEmpty, value.count <= 96, !value.uppercased().contains("MT:"),
                  !value.uppercased().contains("X-HM:") else { continue }
            switch key {
            case "model", "model no", "model no.", "model number", "model numarası":
                model = String(value.components(separatedBy: " Ver:")[0].prefix(64))
            case "manufacturer", "manufactured by", "üretici", "marka", "brand":
                manufacturer = value
            case "product", "product name", "ürün adı", "ürün":
                name = value
            case "s/n", "sn", "serial", "serial number", "seri no", "seri numarası":
                serial = value
            default: break
            }
        }
    }
}

struct LabelScan {
    let code: ScanResult
    let label: ProductLabel

    init(_ code: ScanResult, lines: [String]) {
        self.code = code
        label = ProductLabel(lines: lines)
    }
}

extension AccessoryDraft {
    init(labelScan: LabelScan) {
        self.init(scan: labelScan.code)
        fillLabel(labelScan.label)
    }

    mutating func attachLabel(_ scan: LabelScan) {
        attach(scan.code)
        fillLabel(scan.label)
    }

    mutating func fillLabel(_ label: ProductLabel) {
        if model.isEmpty { model = label.model }
        if manufacturer.isEmpty { manufacturer = label.manufacturer }
        if serialNumber.isEmpty { serialNumber = label.serial }
        if productName.isEmpty { productName = label.name }
        completeFromModel()
    }

    mutating func completeFromModel() {
        if let result = MatterCatalog.shared?.identify(model: model, vendor: manufacturer) {
            if manufacturer.isEmpty { manufacturer = result.vendor }
            if productName.isEmpty { productName = result.name }
            if category == .unknown && !(ecosystem == .homeKit && setupPayload != nil) {
                category = result.category
            }
        }
        if !productName.isEmpty && (trimmedName.isEmpty || name == category.displayName) {
            name = productName
        }
    }
}

extension ProductLabel {
    static func pairingCode(in lines: [String]) -> ScanResult? {
        let candidates = lines.filter { line in
            let upper = line.uppercased()
            return !["SERIAL", "S/N", "MODEL", "SERİ", "MAC", "SN:"].contains { upper.contains($0) }
        }
        let parsed = candidates.compactMap(SetupCodeParser.parse)
        return parsed.first(where: \.isFullPayload) ?? parsed.first ?? SetupCodeParser.parse(candidates.joined(separator: " "))
    }
}
