import SwiftData
import SwiftUI

@main
struct HomePassApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    #if PREVIEW_INVENTORY && targetEnvironment(simulator)
    private let container = HomePassApp.preview()
    #else
    private let container = Persistence.makeContainer()
    #endif

    var body: some Scene {
        WindowGroup {
            VaultTabs()
                .modifier(AutomaticBackup())
                .modifier(LaunchSplash())
                .background(PrivacyShield())
                #if PREVIEW_INVENTORY && targetEnvironment(simulator)
                .preferredColorScheme(UserDefaults.standard.bool(forKey: "previewDark") ? .dark : nil)
                .onAppear { if UserDefaults.standard.bool(forKey: "longNames") { HomePassApp.copySamplePicture() } }
                #endif
        }
        .modelContainer(container)
    }
}

#if PREVIEW_INVENTORY && targetEnvironment(simulator)
extension HomePassApp {
    @MainActor static func preview() -> ModelContainer {
        let container = try! ModelContainer(for: Accessory.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        if UserDefaults.standard.bool(forKey: "serialFixture") {
            for n in 0...1 {
                let row = Accessory(name: n == 0 ? "Eksik lamba" : "Diğer lamba", setupCode: "", category: .lightbulb)
                row.homeAccessoryID = UUID()
                row.homeName = "Test"
                row.model = "L930"
                row.checkedAt = .now
                row.serialNumber = n == 0 ? nil : "TEST5678"
                container.mainContext.insert(row)
            }
            try! container.mainContext.save()
            return container
        }
        if UserDefaults.standard.bool(forKey: "longNames") {
            let leak = Accessory(name: "KLIPPBOK water leak sensor", setupCode: "1234-567-8901", setupPayload: "MT:ORNEK12345678901",
                                 ecosystem: .matter, manufacturer: "IKEA of Sweden", model: "E2493")
            let strip = Accessory(name: "Tapo Smart Light Strip, Multicolor", setupCode: "123-45-678", category: .lightbulb,
                                  manufacturer: "Big Field Global PTE. Ltd.", model: "L930")
            for item in [leak, strip] { container.mainContext.insert(item) }
        } else { sampleDevices(container.mainContext) }
        try! container.mainContext.save()
        return container
    }

    // Stands in for a picture copied from a web page. Drawing before launch would fix the accent colour to blue.
    @MainActor static func copySamplePicture() {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        UIPasteboard.general.image = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 600), format: format).image { _ in
            UIColor(white: 0.93, alpha: 1).setFill()
            UIBezierPath(roundedRect: CGRect(x: 150, y: 40, width: 300, height: 520), cornerRadius: 150).fill()
            UIColor(white: 0.55, alpha: 1).setFill()
            UIBezierPath(ovalIn: CGRect(x: 260, y: 360, width: 80, height: 80)).fill()
        }
    }

    // Invented devices and codes.
    @MainActor private static func sampleDevices(_ context: ModelContext) {
        typealias Row = (name: String, code: String, category: AccessoryCategory, room: String, maker: String, price: Int, favorite: Bool)
        let rows: [Row] = [
            ("Işık şeridi", "482-16-305", .lightbulb, "Salon", "Nanoleaf", 2490, true),
            ("Tavan ışığı", "730-52-918", .lightbulb, "Salon", "Philips Hue", 1890, false),
            ("HomePod mini", "3497-011-2332", .homePod, "Salon", "Apple", 4999, false),
            ("Klima", "", .airConditioner, "Salon", "Daikin", 0, false),
            ("Ön kapı kilidi", "195-84-627", .doorLock, "Giriş", "Aqara", 6790, true),
            ("Kapı zili", "", .videoDoorbell, "Giriş", "Aqara", 3290, false),
            ("Hareket sensörü", "361-07-452", .sensor, "Giriş", "Eve", 1450, false),
            ("Kahve makinesi", "2104-885-1967", .outlet, "Mutfak", "Eve", 1290, true),
            ("Tezgâh ışığı", "548-29-716", .lightbulb, "Mutfak", "IKEA", 690, false),
            ("Komodin lambası", "613-40-285", .lightbulb, "Yatak Odası", "IKEA", 790, false),
            ("Perde", "907-31-564", .windowCovering, "Yatak Odası", "SwitchBot", 2850, true),
            ("Hava temizleyici", "", .airPurifier, "Yatak Odası", "Xiaomi", 5400, false),
            ("Masa lambası", "274-68-103", .lightbulb, "Ofis", "Philips Hue", 1990, true),
            ("Akıllı priz", "816-95-340", .outlet, "Ofis", "Meross", 540, false)
        ]
        for (n, row) in rows.enumerated() {
            let item = Accessory(name: row.name, setupCode: row.code, ecosystem: row.code.count > 10 ? .matter : .homeKit,
                                 category: row.category, manufacturer: row.maker, room: row.room, isFavorite: row.favorite)
            if !row.code.isEmpty { item.setupPayload = (row.code.count > 10 ? "MT:ORNEK" : "X-HM://ORNEK") + row.code.filter(\.isNumber) }
            if row.price > 0 { item.price = Decimal(row.price) }
            if n % 3 != 2 { item.serialNumber = "ORNEK\(1000 + n)" }
            if n % 2 == 0 { item.warrantyEnd = Date().addingTimeInterval(n == 12 ? 10 * 86400 : Double(200 + n * 20) * 86400) }
            context.insert(item)
            if row.name == UserDefaults.standard.string(forKey: "tapReminder") { ReminderTap.shared.device = item.uuid }
        }
    }
}
#endif
