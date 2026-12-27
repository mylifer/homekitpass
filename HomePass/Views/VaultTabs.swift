import SwiftData
import SwiftUI
import UserNotifications

struct VaultTabs: View {
    #if PREVIEW_INVENTORY && targetEnvironment(simulator)
    @State private var tab = UserDefaults.standard.integer(forKey: "previewTab")
    #else
    @State private var tab = 0
    #endif
    @AppStorage("openScanner") private var openScanner = false
    @State private var shortcut = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Accessory> { $0.archivedAt != nil }) private var removed: [Accessory]
    @Query private var records: [Accessory]
    @AppStorage("remind") private var remind = false

    var body: some View {
        TabView(selection: $tab) {
            HomeView(tab: $tab).tabItem { Label("Ana Sayfa", systemImage: "house.fill") }.tag(0)
            AccessoryListView().tabItem { Label("Cihazlar", systemImage: "square.grid.2x2.fill") }.tag(1)
            ScanHub().tabItem { Label("Tara", systemImage: "viewfinder") }.tag(2)
            SettingsView(embedded: true).tabItem { Label("Ayarlar", systemImage: "gearshape.fill") }.tag(3)
        }
        .sensoryFeedback(.selection, trigger: tab)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            HomeTrace.record(.memory)
        }
        .onChange(of: openScanner, initial: true) { _, scan in
            guard scan else { return }
            openScanner = false
            tab = 2
            shortcut = true
        }
        .onChange(of: ReminderTap.shared.device, initial: true) { _, device in
            if device != nil { tab = 0 }
        }
        .sheet(isPresented: $shortcut) { AddAccessoryFlow(mode: .scan) }
        .onChange(of: phase, initial: true) { _, value in
            if value == .active {
                for item in removed where (item.deletionDate ?? .distantFuture) <= Date() {
                    context.delete(item)
                }
            }
        }
        .task(id: ReminderPlan(items: records, enabled: remind)) {
            let plan = ReminderPlan(items: records, enabled: remind)
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            await plan.schedule()
        }
    }
}

extension View {
    @ViewBuilder func vaultGlass() -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular, in: .rect(cornerRadius: 24))
        } else {
            background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
        }
    }

    @ViewBuilder func origin(_ id: UUID, in space: Namespace.ID, enabled: Bool) -> some View {
        if #available(iOS 18, *), enabled { matchedTransitionSource(id: id, in: space) }
        else { self }
    }

    @ViewBuilder func zoom(_ id: UUID, in space: Namespace.ID, enabled: Bool) -> some View {
        if #available(iOS 18, *), enabled { navigationTransition(.zoom(sourceID: id, in: space)) }
        else { self }
    }
}

struct ProductImage: View {
    let item: Accessory
    var size: CGFloat = 48
    var body: some View {
        if let data = item.devicePhoto, let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill()
                .frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: size * 0.28))
        } else {
            CategoryIcon(symbol: item.symbolName, size: size)
        }
    }
}
