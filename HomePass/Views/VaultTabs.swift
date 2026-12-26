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
            CategoryIcon(category: item.category, size: size)
        }
    }
}

struct InventoryGroup: View {
    let title: String
    var editSerial = false
    let includes: (Accessory) -> Bool
    @State private var serialItem: Accessory?
    @State private var selectedID: UUID?
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }, sort: \Accessory.name) private var items: [Accessory]
    var body: some View {
        let results = items.filter(includes)
        List(results) { item in
            Button {
                if editSerial { serialItem = item }
                else { selectedID = item.uuid }
            } label: {
                HStack {
                    AccessoryRow(accessory: item, copies: false)
                    if copies(item) { Color.clear.frame(width: 44, height: 44) }
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            // Beside the row's button, not inside it, so each keeps its own tap.
            .overlay(alignment: .trailing) {
                if copies(item) { CopyCodeButton(accessory: item).padding(.trailing, 18) }
            }
        }.navigationTitle(title)
        .sheet(item: $serialItem) { item in SerialEditor(item: item) }
        // Saving the missing value removes the source row. Keep the destination
        // anchored to the full collection until the user navigates back.
        .navigationDestination(item: $selectedID) { id in
            if let item = items.first(where: { $0.uuid == id }) {
                AccessoryDetailView(accessory: item)
            } else {
                ContentUnavailableView("Kayıt bulunamadı", systemImage: "archivebox")
            }
        }
        .overlay { if results.isEmpty { ContentUnavailableView("Kayıt yok", systemImage: "checkmark.circle") } }
    }

    private func copies(_ item: Accessory) -> Bool { !editSerial && !item.setupCode.isEmpty }
}
