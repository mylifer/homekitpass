import Foundation

/// Keep only explicit product fields from the label. Never use a PIN or setup ID as a model.
struct ProductLabel: Equatable {
    var name = ""
    var manufacturer = ""
    var model = ""
    var serial = ""

    init() {}

    init(lines: [String]) {
        let found = SerialReader.candidates(lines: lines, barcodes: [])
        if found.count == 1 { serial = found[0] }
        for line in lines.flatMap({ $0.components(separatedBy: .newlines) }) {
            let normalized = line.replacingOccurrences(
                of: #"(?i)^\s*(model(?: no\.?| number| numarası)?|s/n|sn|serial number|üretici|manufacturer|product name|ürün adı)\s+([A-Za-z0-9])"#,
                with: "$1:$2", options: .regularExpression)
            let parts = normalized.split(maxSplits: 1, whereSeparator: { $0 == ":" || $0 == "：" })
            guard parts.count == 2 else { continue }
            let key = parts[0].trimmingCharacters(in: .whitespaces).lowercased()
            let value = parts[1].trimmingCharacters(in: .whitespaces)
            guard !value.isEmpty, value.count <= 96, !value.uppercased().contains("MT:"),
                  !value.uppercased().contains("X-HM:") else { continue }
            switch key {
            case "model", "model no", "model no.", "model number", "model numarası":
                let raw = value.components(separatedBy: " Ver:")[0]
                model = String(raw.components(separatedBy: " S/N:")[0].prefix(64))
            case "manufacturer", "manufactured by", "üretici", "marka", "brand":
                manufacturer = value
            case "product", "product name", "ürün adı", "ürün":
                name = value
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

    mutating func resolveProduct() {
        if let id = matterIdentity, let catalog = MatterCatalog.shared {
            fillProduct(id, from: catalog)
        }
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
            return SerialReader.tagged(line).isEmpty && !["SERIAL", "S/N", "MODEL", "SERİ", "MAC", "SN:"].contains { upper.contains($0) }
        }
        let parsed = candidates.compactMap(SetupCodeParser.parse)
        return parsed.first(where: \.isFullPayload) ?? parsed.first ?? SetupCodeParser.parse(candidates.joined(separator: " "))
    }
}

/// Only tagged text is eligible for automatic import. Bare barcode values
/// are offered in the dedicated scanner for the user to verify.
enum SerialReader {
    private static let tag = try! NSRegularExpression(
        pattern: #"(?:^|[\s,;])(?:s\s*/\s*n|sn|serial(?:\s+(?:number|no\.?))?|seri\s+(?:no\.?|numarası))\s*(?:[:：=#]\s*|\s+)([A-Z0-9][A-Z0-9._/-]{2,63})(?=$|[\s,;])"#,
        options: .caseInsensitive)

    static func tagged(_ line: String) -> [String] {
        tag.matches(in: line, range: NSRange(line.startIndex..., in: line)).compactMap {
            guard let range = Range($0.range(at: 1), in: line) else { return nil }
            let value = String(line[range])
            guard !["N/A", "NONE", "UNKNOWN", "NUMBER"].contains(value.uppercased()) else { return nil }
            return value
        }
    }

    static func candidates(lines: [String], barcodes: [String]) -> [String] {
        var results = lines.flatMap(tagged)
        for raw in barcodes {
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let upper = text.uppercased()
            if upper.hasPrefix("MT:") {
                if let serial = MatterSetupPayload(payload: text)?.serialNumber, !serial.isEmpty {
                    results.append(serial)
                }
                continue
            }
            guard !upper.hasPrefix("X-HM:"), !text.contains("://") else { continue }
            let marked = tagged(text)
            if !marked.isEmpty { results += marked; continue }
            guard text.range(of: #"^[A-Za-z0-9][A-Za-z0-9._/-]{2,63}$"#, options: .regularExpression) != nil,
                  !upper.hasPrefix("MAC-"), !upper.hasPrefix("PIN-"),
                  !([8,11,21].contains(SetupCodeFormatter.digits(text).count) &&
                    text.allSatisfy({ $0.isNumber || $0 == "-" })) else { continue }
            results.append(text)
        }
        var seen = Set<String>()
        return results.filter { seen.insert($0.uppercased()).inserted }
    }

    static func key(_ value: String?) -> String {
        (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
}
