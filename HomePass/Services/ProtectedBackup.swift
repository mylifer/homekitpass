import CommonCrypto
import CryptoKit
import Foundation

/// Version 1 envelope. Salt and AES-GCM nonce are independently randomized per export.
enum ProtectedBackup {
    private struct Envelope: Codable {
        let homePassEncrypted: Int
        let salt: Data
        let sealed: Data
    }

    enum Failure: LocalizedError {
        case invalid, key
        var errorDescription: String? {
            switch self {
            case .invalid: "Parola yanlış veya yedek bozuk."
            case .key: "Yedek şifrelenemedi."
            }
        }
    }

    static func isProtected(_ data: Data) -> Bool {
        struct Header: Decodable { let homePassEncrypted: Int }
        return (try? JSONDecoder().decode(Header.self, from: data)) != nil
    }

    private static func derive(_ password: String, salt: Data) throws -> SymmetricKey {
        var bytes = [UInt8](repeating: 0, count: 32)
        let result = password.withCString { raw in
            salt.withUnsafeBytes { value in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), raw, password.utf8.count,
                                      value.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                      CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600_000, &bytes, 32)
            }
        }
        guard result == kCCSuccess else { throw Failure.key }
        return SymmetricKey(data: bytes)
    }

    static func seal(_ data: Data, password: String) throws -> Data {
        let salt = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let key = try derive(password, salt: salt)
        guard let combined = try AES.GCM.seal(data, using: key).combined else { throw Failure.key }
        return try JSONEncoder().encode(Envelope(homePassEncrypted: 1, salt: salt, sealed: combined))
    }

    static func open(_ data: Data, password: String) throws -> Data {
        do {
            let envelope = try JSONDecoder().decode(Envelope.self, from: data)
            guard envelope.homePassEncrypted == 1, envelope.salt.count == 16 else { throw Failure.invalid }
            let key = try derive(password, salt: envelope.salt)
            return try AES.GCM.open(AES.GCM.SealedBox(combined: envelope.sealed), using: key)
        } catch { throw Failure.invalid }
    }
}
