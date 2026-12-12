import Foundation

// MARK: - Biçimlendirme ve doğrulama

enum SetupCodeFormatter {
    static func digits(_ string: String) -> String {
        String(string.unicodeScalars.filter { CharacterSet.decimalDigits.contains($0) && $0.isASCII }.map(Character.init))
    }

    /// "12345678" -> "123-45-678"
    static func formatHomeKit(_ string: String) -> String {
        group(String(digits(string).prefix(8)), sizes: [3, 2, 3])
    }

    /// "34970112332" -> "3497-011-2332" (21 haneli uzun kodları da gruplar)
    static func formatMatter(_ string: String) -> String {
        group(String(digits(string).prefix(21)), sizes: [4, 3, 4, 5, 5])
    }

    static func format(_ string: String, for ecosystem: Ecosystem) -> String {
        switch ecosystem {
        case .homeKit: formatHomeKit(string)
        case .matter: formatMatter(string)
        }
    }

    static func isValid(_ string: String, for ecosystem: Ecosystem) -> Bool {
        switch ecosystem {
        case .homeKit: isValidHomeKit(string)
        case .matter: isValidMatterManual(string)
        }
    }

    /// HomeKit kodları 8 hanelidir; HAP spesifikasyonu bazı basit kodları yasaklar.
    static func isValidHomeKit(_ string: String) -> Bool {
        let d = digits(string)
        guard d.count == 8 else { return false }
        let forbidden: Set<String> = Set((0...9).map { String(repeating: String($0), count: 8) })
            .union(["12345678", "87654321"])
        return !forbidden.contains(d)
    }

    /// Matter manuel eşleştirme kodu 11 veya 21 hanelidir ve Verhoeff kontrol hanesi içerir.
    static func isValidMatterManual(_ string: String) -> Bool {
        let d = digits(string)
        guard d.count == 11 || d.count == 21 else { return false }
        return Verhoeff.validate(d)
    }

    private static func group(_ digits: String, sizes: [Int]) -> String {
        var parts: [String] = []
        var rest = Substring(digits)
        for size in sizes where !rest.isEmpty {
            parts.append(String(rest.prefix(size)))
            rest = rest.dropFirst(size)
        }
        return parts.joined(separator: "-")
    }
}

// MARK: - Verhoeff kontrol hanesi (Matter manuel kodu)

enum Verhoeff {
    private static let d: [[Int]] = [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
        [1, 2, 3, 4, 0, 6, 7, 8, 9, 5],
        [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
        [3, 4, 0, 1, 2, 8, 9, 5, 6, 7],
        [4, 0, 1, 2, 3, 9, 5, 6, 7, 8],
        [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
        [6, 5, 9, 8, 7, 1, 0, 4, 3, 2],
        [7, 6, 5, 9, 8, 2, 1, 0, 4, 3],
        [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
        [9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
    ]
    private static let p: [[Int]] = [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
        [1, 5, 7, 6, 2, 8, 3, 0, 9, 4],
        [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
        [8, 9, 1, 6, 0, 4, 3, 5, 2, 7],
        [9, 4, 5, 3, 1, 2, 6, 8, 7, 0],
        [4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
        [2, 7, 9, 3, 8, 0, 6, 4, 1, 5],
        [7, 0, 4, 6, 9, 1, 3, 2, 5, 8],
    ]
    private static let inv = [0, 4, 3, 2, 1, 5, 6, 7, 8, 9]

    static func checkDigit(for digits: String) -> Int {
        var c = 0
        for (i, ch) in digits.reversed().enumerated() {
            guard let n = ch.wholeNumberValue else { continue }
            c = d[c][p[(i + 1) % 8][n]]
        }
        return inv[c]
    }

    static func validate(_ digits: String) -> Bool {
        var c = 0
        for (i, ch) in digits.reversed().enumerated() {
            guard let n = ch.wholeNumberValue else { return false }
            c = d[c][p[i % 8][n]]
        }
        return c == 0
    }
}

// MARK: - HomeKit QR içeriği (X-HM://)

/// HomeKit QR içeriği: "X-HM://" + 9 karakter base36 + 4 karakter kurulum kimliği.
///
/// 45 bitlik değer: kurulum kodu (bit 0-26), bayraklar (27-30), kategori (31-38).
struct HomeKitSetupPayload: Equatable {
    static let prefix = "X-HM://"
    /// Bayrak bit 1: IP üzerinden eşleştirme. Bilinmediğinde varsayılan olarak kullanılır.
    static let defaultFlags = 2

    /// Yalnızca rakamlar, 8 hane.
    var setupCode: String
    var category: Int
    var flags: Int
    var setupID: String?

    init(setupCode: String, category: Int, flags: Int = HomeKitSetupPayload.defaultFlags, setupID: String?) {
        self.setupCode = SetupCodeFormatter.digits(setupCode)
        self.category = category
        self.flags = flags
        self.setupID = setupID
    }

    init?(payload: String) {
        let upper = payload.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard upper.hasPrefix(Self.prefix) else { return nil }
        let body = upper.dropFirst(Self.prefix.count)
        guard body.count >= 9, let value = UInt64(String(body.prefix(9)), radix: 36) else { return nil }

        let code = value & 0x7FF_FFFF
        guard code <= 99_999_999 else { return nil }
        setupCode = String(format: "%08llu", code)
        flags = Int((value >> 27) & 0xF)
        category = Int((value >> 31) & 0xFF)

        let id = String(body.dropFirst(9).prefix(4))
        setupID = Self.isValidSetupID(id) ? id : nil
    }

    static func isValidSetupID(_ id: String?) -> Bool {
        guard let id, id.count == 4 else { return false }
        return id.unicodeScalars.allSatisfy { CharacterSet.alphanumerics.contains($0) && $0.isASCII }
    }

    var formattedSetupCode: String { SetupCodeFormatter.formatHomeKit(setupCode) }

    /// QR içeriğini üretir; kurulum kimliği olmadan Ev uygulaması kodu tanımaz.
    var payloadString: String? {
        guard let setupID, Self.isValidSetupID(setupID),
              setupCode.count == 8, let code = UInt64(setupCode) else { return nil }
        let value = code
            | (UInt64(flags & 0xF) << 27)
            | (UInt64(category & 0xFF) << 31)
        let encoded = String(value, radix: 36, uppercase: true)
        let padded = String(repeating: "0", count: max(0, 9 - encoded.count)) + encoded
        return Self.prefix + padded + setupID.uppercased()
    }
}

// MARK: - Matter QR içeriği (MT:)

/// Matter QR içeriği: "MT:" + base38 ile kodlanmış 88 bitlik veri (+ isteğe bağlı TLV).
struct MatterSetupPayload: Equatable {
    static let prefix = "MT:"
    private static let alphabet = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-.")

    var version: Int
    var vendorID: Int
    var productID: Int
    var commissioningFlow: Int
    var discoveryCapabilities: Int
    var discriminator: Int
    var passcode: Int
    var serialNumber: String?

    init?(payload: String) {
        let upper = payload.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard upper.hasPrefix(Self.prefix) else { return nil }
        // Birden fazla cihaz içeren kodlar "*" ile ayrılır; ilkini alıyoruz.
        let body = upper.dropFirst(Self.prefix.count).split(separator: "*").first.map(String.init) ?? ""
        guard let bytes = Self.base38Decode(body), bytes.count >= 11 else { return nil }

        var reader = BitReader(bytes: Array(bytes.prefix(11)))
        version = reader.read(3)
        vendorID = reader.read(16)
        productID = reader.read(16)
        commissioningFlow = reader.read(2)
        discoveryCapabilities = reader.read(8)
        discriminator = reader.read(12)
        passcode = reader.read(27)
        serialNumber = Self.serial(in: bytes.dropFirst(11))

        guard version == 0, passcode > 0, passcode < 100_000_000 else { return nil }
    }

    /// 11 haneli manuel eşleştirme kodu (ör. "3497-011-2332").
    var manualPairingCode: String {
        let shortDiscriminator = (discriminator >> 8) & 0xF
        let chunk1 = shortDiscriminator >> 2
        let chunk2 = ((shortDiscriminator & 0x3) << 14) | (passcode & 0x3FFF)
        let chunk3 = passcode >> 14
        let base = "\(chunk1)" + String(format: "%05d", chunk2) + String(format: "%04d", chunk3)
        return SetupCodeFormatter.formatMatter(base + "\(Verhoeff.checkDigit(for: base))")
    }

    // Matter optional data is an anonymous TLV structure. Only context tag 0
    // is a serial number. Ignore unsupported or malformed optional data.
    private static func serial(in data: ArraySlice<UInt8>) -> String? {
        guard data.first == 0x15, data.last == 0x18 else { return nil }
        var fields = data.dropFirst().dropLast()
        var serial: String?
        while !fields.isEmpty {
            guard let control = fields.popFirst(), control >> 5 == 1,
                  let tag = fields.popFirst() else { return nil }
            let type = Int(control & 31)
            let count: Int
            switch type {
            case 0...7: count = 1 << (type % 4)
            case 8, 9, 20: count = 0
            case 10, 11: count = type == 10 ? 4 : 8
            case 12...19:
                let size = 1 << (type % 4)
                guard fields.count >= size else { return nil }
                let length = fields.prefix(size).reversed().reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
                fields = fields.dropFirst(size)
                guard length <= fields.count else { return nil }
                count = Int(length)
            default: return nil
            }
            guard fields.count >= count else { return nil }
            let value = fields.prefix(count)
            fields = fields.dropFirst(count)
            guard tag == 0 else { continue }
            guard serial == nil else { return nil }
            if (12...15).contains(type), (1...32).contains(count),
               let text = String(bytes: value, encoding: .utf8),
               text.rangeOfCharacter(from: .controlCharacters) == nil {
                serial = text
            } else if (4...6).contains(type) {
                serial = String(value.reversed().reduce(UInt32(0)) { ($0 << 8) | UInt32($1) })
            } else { return nil }
        }
        return serial
    }

    private static func base38Decode(_ string: String) -> [UInt8]? {
        let chars = Array(string)
        var bytes: [UInt8] = []
        var index = 0
        while index < chars.count {
            let remaining = chars.count - index
            let chunkLength: Int
            let byteCount: Int
            switch remaining {
            case 5...: (chunkLength, byteCount) = (5, 3)
            case 4: (chunkLength, byteCount) = (4, 2)
            case 2: (chunkLength, byteCount) = (2, 1)
            default: return nil
            }
            var value: UInt32 = 0
            // İlk karakter en düşük basamaktır.
            for ch in chars[index..<(index + chunkLength)].reversed() {
                guard let digit = alphabet.firstIndex(of: ch) else { return nil }
                value = value * 38 + UInt32(digit)
            }
            for k in 0..<byteCount {
                bytes.append(UInt8((value >> (8 * UInt32(k))) & 0xFF))
            }
            index += chunkLength
        }
        return bytes
    }

    private struct BitReader {
        let bytes: [UInt8]
        var position = 0

        mutating func read(_ count: Int) -> Int {
            var result = 0
            for i in 0..<count {
                let bit = position + i
                let byte = Int(bytes[bit / 8])
                result |= ((byte >> (bit % 8)) & 1) << i
            }
            position += count
            return result
        }
    }
}

// MARK: - Tarama sonucu

enum ScanResult: Equatable {
    case homeKitPayload(HomeKitSetupPayload, raw: String)
    case matterPayload(MatterSetupPayload, raw: String)
    /// Yalnızca 8 haneli HomeKit kodu (ör. etiket üzerindeki metin).
    case homeKitCode(String)
    /// Yalnızca Matter manuel eşleştirme kodu.
    case matterManualCode(String)

    var isFullPayload: Bool {
        switch self {
        case .homeKitPayload, .matterPayload: true
        case .homeKitCode, .matterManualCode: false
        }
    }
}

enum SetupCodeParser {
    private static let homeKitPattern = try! NSRegularExpression(
        pattern: #"(?<![0-9])([0-9]{3})[-\s]?([0-9]{2})[-\s]?([0-9]{3})(?![0-9])"#
    )
    private static let matterPattern = try! NSRegularExpression(
        pattern: #"(?<![0-9])([0-9]{4})[-\s]?([0-9]{3})[-\s]?([0-9]{4})(?:[-\s]?[0-9]{5}[-\s]?[0-9]{5})?(?![0-9])"#
    )

    /// QR içeriğini veya serbest metni çözümler.
    static func parse(_ string: String) -> ScanResult? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        let upper = trimmed.uppercased()

        if let range = upper.range(of: HomeKitSetupPayload.prefix) {
            let raw = String(upper[range.lowerBound...].prefix(HomeKitSetupPayload.prefix.count + 13))
            if let payload = HomeKitSetupPayload(payload: raw) {
                return .homeKitPayload(payload, raw: raw)
            }
        }
        if let range = upper.range(of: MatterSetupPayload.prefix) {
            let raw = String(upper[range.lowerBound...].prefix { !$0.isWhitespace })
            if let payload = MatterSetupPayload(payload: raw) {
                return .matterPayload(payload, raw: raw)
            }
        }

        let ns = trimmed as NSString
        let fullRange = NSRange(location: 0, length: ns.length)

        for match in matterPattern.matches(in: trimmed, range: fullRange) {
            let code = SetupCodeFormatter.digits(ns.substring(with: match.range))
            if SetupCodeFormatter.isValidMatterManual(code) {
                return .matterManualCode(SetupCodeFormatter.formatMatter(code))
            }
        }
        for match in homeKitPattern.matches(in: trimmed, range: fullRange) {
            let code = SetupCodeFormatter.digits(ns.substring(with: match.range))
            if SetupCodeFormatter.isValidHomeKit(code) {
                return .homeKitCode(SetupCodeFormatter.formatHomeKit(code))
            }
        }
        return nil
    }
}
