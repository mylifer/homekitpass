import Foundation

/// Keep only explicit product fields from the label. Never use a PIN or setup ID as a model.
struct ProductLabel: Equatable {
    var name = ""
    var manufacturer = ""
    var model = ""
    var serial = ""

    init() {}

    init(lines: [String], barcodes: [String] = []) {
        let lines = lines + SerialReader.serialLines(barcodes)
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

    init(_ code: ScanResult, lines: [String], barcodes: [String] = []) {
        self.code = code
        label = ProductLabel(lines: lines, barcodes: barcodes)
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
    static func homeValue(_ raw: Any?) -> String {
        guard let text = raw as? String else { return "" }
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...64).contains(value.count), value.rangeOfCharacter(from: .controlCharacters) == nil,
              !["UNKNOWN", "NONE", "N/A", "NULL", "-", "NOT AVAILABLE"].contains(value.uppercased()),
              !value.allSatisfy({ $0 == "0" }) else { return "" }
        return value
    }

    // A second barcode is evidence only with an explicit serial tag or GS1 AI (21).
    static func serialLines(_ barcodes: [String]) -> [String] {
        barcodes.compactMap { raw in
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.contains("://"), !text.uppercased().hasPrefix("MT:") else { return nil }
            if let match = text.range(of: #"^(?:\(01\)[0-9]{14})?\(21\)[A-Za-z0-9._/-]{3,20}$"#, options: .regularExpression) {
                return "S/N: " + String(text[match].split(separator: ")").last!)
            }
            return tagged(text).isEmpty ? nil : text
        }
    }

    private static let tag = try! NSRegularExpression(
        pattern: #"(?:^|[\s,;])(?:s\s*/\s*n|sn|serial(?:\s*(?:number|no\.?))?|seri\s+(?:no\.?|numarası))\s*(?:[:：=#]\s*|\s+)([A-Z0-9][A-Z0-9._/-]{2,63})(?=$|[\s,;])"#,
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

extension SerialReader {
    // Vision can split a settings row into two observations. Only pair boxes
    // on the same row, and only suggest results for explicit user review.
    static func screenRows(_ rows: [(String, CGRect)]) -> [String] {
        var values = [String]()
        for (label, box) in rows {
            let title = label.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ":：")))
            guard title.range(of: #"(?i)^(?:serial number|serial no\.?|seri numarası|seri numarasi|seri no\.?|s/n|sn)$"#, options: .regularExpression) != nil else { continue }
            let right = rows.filter { _, candidate in
                candidate.minX > box.maxX && abs(candidate.midY - box.midY) < min(box.height, candidate.height) * 0.55
            }
            if right.count == 1, let value = right.first?.0,
               value.range(of: #"^[A-Za-z0-9][A-Za-z0-9._/-]{2,63}$"#, options: .regularExpression) != nil {
                values += tagged("S/N: " + value)
            }
        }
        return values
    }
}
