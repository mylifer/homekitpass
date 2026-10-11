import Foundation
import SwiftData

enum Persistence {
    /// iCloud senkronizasyonu için kullanılacak CloudKit kapsayıcısı.
    /// Ücretli Apple Developer hesabında Signing & Capabilities > iCloud altında
    /// aynı kimlikle oluşturulmalıdır (bkz. README).
    static let cloudKitContainerID = "iCloud.com.mylifer.homekitpass"

    /// `CLOUDKIT_SYNC` derleme bayrağı tanımlıysa veriler iCloud'a senkronize edilir.
    /// Ücretsiz Apple ID ile CloudKit kullanılamadığı için varsayılan olarak kapalıdır.
    static var isCloudSyncEnabled: Bool {
        #if CLOUDKIT_SYNC
        true
        #else
        false
        #endif
    }

    static func makeContainer() -> ModelContainer {
        let schema = Schema([Accessory.self])
        let configuration: ModelConfiguration
        #if CLOUDKIT_SYNC
        configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .private(cloudKitContainerID))
        #else
        configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        #endif

        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // CloudKit yapılandırması hatalıysa en azından yerel depolamayla açılsın.
            let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            if let container = try? ModelContainer(for: schema, configurations: [local]) {
                return container
            }
            fatalError("Veri deposu açılamadı: \(error)")
        }
    }
}
