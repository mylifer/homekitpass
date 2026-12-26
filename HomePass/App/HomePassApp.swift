import SwiftData
import SwiftUI

@main
struct HomePassApp: App {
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
        for (n, name) in ["Işık şeridi", "Masa lambası", "Akıllı priz", "Hava sensörü", "Kapı zili", "Tavan ışığı"].enumerated() {
            let item = Accessory(name: name, setupCode: n < 4 ? "111-11-11\(n + 2)" : "",
                                 category: [AccessoryCategory.lightbulb,.lightbulb,.outlet,.sensor,.videoDoorbell,.lightbulb][n],
                                 room: ["Salon","Ofis","Ofis","Salon","Giriş","Giriş"][n], isFavorite: n < 3)
            item.price = Decimal(450 * (n + 1))
            item.warrantyEnd = n == 1 ? Date().addingTimeInterval(864000) : nil
            container.mainContext.insert(item)
        }
        try! container.mainContext.save()
        return container
    }
}
#endif
