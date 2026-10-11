import SwiftData
import SwiftUI

@main
struct HomePassApp: App {
    private let container = Persistence.makeContainer()

    var body: some Scene {
        WindowGroup {
            AccessoryListView()
        }
        .modelContainer(container)
    }
}
