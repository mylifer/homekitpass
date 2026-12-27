import UIKit
import UniformTypeIdentifiers

@MainActor enum CodeClipboard {
    // How long "copied" stays on screen. Slow test machines need longer to see it.
    #if PREVIEW_INVENTORY && targetEnvironment(simulator)
    static let notice = Duration.seconds(10)
    #else
    static let notice = Duration.seconds(2)
    #endif

    static func copy(_ code: String) {
        guard !code.isEmpty else { return }
        UIPasteboard.general.setItems([[UTType.plainText.identifier: code]],
            options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(60)])
    }
}
