import CryptoKit
import Foundation

struct HomeAdvertisement: Equatable {
    let id: String
    let model: String
    let serial: String

    // HAP setup hash is a short discovery hint, not proof of device identity.
    init?(setupID: String, fields: [String: String]) {
        guard HomeKitSetupPayload.isValidSetupID(setupID),
              let id = fields["id"]?.uppercased(),
              id.range(of: #"^(?:[0-9A-F]{2}:){5}[0-9A-F]{2}$"#, options: .regularExpression) != nil,
              let hash = fields["sh"], let bytes = Data(base64Encoded: hash),
              bytes == Data(SHA512.hash(data: Data((setupID.uppercased() + id).utf8)).prefix(4))
        else { return nil }
        self.id = id
        model = SerialReader.homeValue(fields["md"])
        // Nonstandard extensions only. Never substitute the HAP ID or MAC.
        let values = Set(["sn", "serialnumber", "serial"].map { SerialReader.homeValue(fields[$0]) }.filter { !$0.isEmpty })
        if values.count == 1, let value = values.first,
           value.range(of: #"^[a-zA-Z0-9][a-zA-Z0-9._/-]{2,63}$"#, options: .regularExpression) != nil,
           value.uppercased().filter({ $0.isHexDigit }) != id.filter({ $0.isHexDigit }) {
            serial = value
        } else { serial = "" }
    }
}
