import AppIntents
import SwiftUI

struct ScanLabelIntent: AppIntent {
    static let title: LocalizedStringResource = "Etiket tarayıcısını aç"
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(true, forKey: "openScanner")
        return .result()
    }
}

struct HomePassShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ScanLabelIntent(), phrases: [
            "\(.applicationName) ile etiket tara",
            "\(.applicationName) ile kod tara"
        ], shortTitle: "Etiket tara", systemImageName: "qrcode.viewfinder")
    }
}
