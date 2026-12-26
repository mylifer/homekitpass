import Foundation

/// Operation milestones only. No device names, identifiers, credentials or error text.
enum HomeTrace: String {
    case detail = "Cihaz ayrıntıları açıldı"
    case serialEditor = "Seri numarası girişi açıldı"
    case serialSaved = "Seri numarası kaydedildi"
    case opening = "Ev bağlantısı başlatıldı"
    case reading = "Cihaz bilgileri okunuyor"
    case ready = "Cihaz listesi hazır"
    case updating = "Bağlı kayıtlar güncelleniyor"
    case saving = "Değişiklikler kaydediliyor"
    case saved = "Kayıt tamamlandı"
    case closed = "Güncelleme ekranı kapandı"
    case failed = "Kayıt başarısız"
    case backup = "Otomatik yedek başladı"
    case backedUp = "Otomatik yedek tamamlandı"
    case backupFailed = "Otomatik yedek başarısız"
    case memory = "Bellek uyarısı"

    static let key = "homeOperationHistory"

    @MainActor static func record(_ step: Self, defaults: UserDefaults = .standard) {
        let stamp = Date().formatted(date: .numeric, time: .standard)
        let old = defaults.string(forKey: key) ?? ""
        let recent = old.split(separator: "\n").prefix(7).map(String.init)
        defaults.set((["\(stamp) · \(step.rawValue)"] + recent).joined(separator: "\n"), forKey: key)
    }
}
