import UIKit
import UniformTypeIdentifiers

@MainActor enum CodeClipboard {
    static func copy(_ code: String) {
        guard !code.isEmpty else { return }
        UIPasteboard.general.setItems([[UTType.plainText.identifier: code]],
            options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(60)])
    }
}
