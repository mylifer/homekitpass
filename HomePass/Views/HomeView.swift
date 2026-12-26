import SwiftData
import SwiftUI

struct HomeView: View {
    @Binding var tab: Int
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }, sort: \Accessory.name) private var items: [Accessory]
    @AppStorage("autoDate") private var autoDate = 0.0
    @AppStorage("autoFailed") private var autoFailed = false
    @AppStorage("lastBackup") private var lastBackup = 0.0
    @AppStorage("showFavs") private var showFavs = true
    @AppStorage("showRecent") private var showRecent = true
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var path = NavigationPath()
    @State private var search = ""
    @State private var importing = false
    @State private var mode: AddAccessoryFlow.Mode?

    private enum Tool: Hashable { case report, moving }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if items.isEmpty { empty }
                else {
                    list.searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always),
                                    prompt: "Cihaz, oda veya kod")
                }
            }
            .navigationTitle("HomePass")
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar { ToolbarItem(placement: .primaryAction) { addMenu } }
            .navigationDestination(for: HomeShelf.self) { shelf in
                InventoryGroup(title: shelf.title, editSerial: shelf == .serial, includes: shelf.filter(items))
            }
            .navigationDestination(for: Tool.self) { tool in
                switch tool {
                case .report: InventoryReport(items: items)
                case .moving: MovingList()
                }
            }
            .navigationDestination(for: Accessory.self) { AccessoryDetailView(accessory: $0) }
        }
        .task(id: ReminderTap.shared.device) {
            guard let device = ReminderTap.shared.device else { return }
            ReminderTap.shared.device = nil
            if let item = items.first(where: { $0.uuid == device }) { path = NavigationPath([item]) }
        }
        .sheet(isPresented: $importing) { HomePicker() }
        .sheet(item: $mode) { AddAccessoryFlow(mode: $0) }
    }

    private var query: String { search.trimmingCharacters(in: .whitespaces) }

    private var list: some View {
        List {
            if query.isEmpty { sections }
            else {
                let results = items.filter { $0.matches(query) }
                if results.isEmpty { ContentUnavailableView.search(text: query).listRowBackground(Color.clear) }
                ForEach(results) { item in
                    NavigationLink(value: item) { AccessoryRow(accessory: item) }
                }
            }
        }
        .listSectionSpacing(24)
        .contentMargins(.top, 6, for: .scrollContent)
    }

    @ViewBuilder private var sections: some View {
        let shelves: [HomeShelf] = [.all, .favorites, .missing, .warranty, .homeKit, .matter]
        Section {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: textSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                ForEach(shelves.filter { showFavs || $0 != .favorites }, id: \.self) { card($0) }
            }
            .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
        }
        Section("Odalar") {
            ForEach(Set(items.map(\.roomTitle)).sorted { $0.localizedCompare($1) == .orderedAscending }, id: \.self) { room in
                link(.room(room))
            }
        }.headerProminence(.increased)

        let checks = [HomeShelf.serial, .duplicates, .maintenance, .offline, .battery].filter { count($0) > 0 }
        if !checks.isEmpty || backupWarning != nil {
            Section("Kontrol listesi") {
                if let backupWarning {
                    Button { tab = 3 } label: { row(backupWarning, "externaldrive.fill", .red) }.buttonStyle(.plain)
                }
                ForEach(checks, id: \.self) { link($0) }
            }.headerProminence(.increased)
        }
        Section {
            NavigationLink(value: Tool.report) { row("Harcama ve envanter", "chart.bar.fill", .indigo) }
            NavigationLink(value: Tool.moving) { row("Taşınma listesi", "shippingbox.fill", .brown) }
        }
        if showRecent {
            Section("Son güncellenenler") {
                ForEach(items.sorted { $0.updatedAt > $1.updatedAt }.prefix(3)) { item in
                    NavigationLink(value: item) { AccessoryRow(accessory: item) }
                }
            }.headerProminence(.increased)
        }
    }

    private var backupWarning: String? {
        if autoFailed { return "Otomatik yedekleme başarısız" }
        let last = max(lastBackup, autoDate)
        guard let latest = items.map(\.updatedAt).max(), latest.timeIntervalSince1970 > last else { return nil }
        return last == 0 ? "İlk parolalı yedeğini oluştur" : "Yedeklenmemiş değişiklikler var"
    }

    private func count(_ shelf: HomeShelf) -> Int { items.filter(shelf.filter(items)).count }

    private func card(_ shelf: HomeShelf) -> some View {
        let total = count(shelf)
        return Button { path.append(shelf) } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    Image(systemName: shelf.symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 38, height: 38).background(shelf.color.gradient, in: Circle())
                    Spacer()
                    Text("\(total)").font(.system(.title, design: .rounded, weight: .bold)).contentTransition(.numericText())
                }
                Text(shelf.title).font(.headline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(shelf.title), \(total) kayıt")
    }

    private func link(_ shelf: HomeShelf) -> some View {
        NavigationLink(value: shelf) { row(shelf.title, shelf.symbol, shelf.color, detail: count(shelf)) }
    }

    private func row(_ title: String, _ symbol: String, _ color: Color, detail: Int? = nil) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .accessibilityHidden(true)
            Text(title)
            Spacer()
            if let detail { Text("\(detail)").foregroundStyle(.secondary).monospacedDigit() }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
    }

    private var addMenu: some View {
        Menu {
            Button("Etiket tara", systemImage: "qrcode.viewfinder") { mode = .scan }
            Button("Apple Ev’den aktar", systemImage: "house") { importing = true }
            Button("Elle ekle", systemImage: "keyboard") { mode = .manual }
        } label: {
            Label("Ekle", systemImage: "plus")
        }
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("İlk cihazını ekle", systemImage: "house")
        } description: {
            Text("Apple Ev’den cihazlarını getir. Etiketleri şimdi veya daha sonra tarayabilirsin.")
        } actions: {
            Button("Apple Ev’den aktar") { importing = true }.buttonStyle(.borderedProminent)
            Button("Etiket tara") { mode = .scan }
            Button("Elle ekle") { mode = .manual }
        }
    }
}

// The groups that the home screen opens.
enum HomeShelf: Hashable {
    case all, favorites, missing, warranty, homeKit, matter
    case serial, duplicates, maintenance, offline, battery
    case room(String)

    var title: String {
        switch self {
        case .all: "Tümü"
        case .favorites: "Favoriler"
        case .missing: "Kodu eksik"
        case .warranty: "Garantisi bitiyor"
        case .homeKit: "HomeKit"
        case .matter: "Matter"
        case .serial: "Seri numarası eksik"
        case .duplicates: "Olası tekrarlar"
        case .maintenance: "Bakım zamanı"
        case .offline: "Son kontrolde çevrimdışı"
        case .battery: "Son kontrolde düşük pil"
        case .room(let name): name
        }
    }

    var symbol: String { look.0 }
    var color: Color { look.1 }

    private var look: (String, Color) {
        switch self {
        case .all: ("tray.full.fill", Color(red: 0, green: 0.50, blue: 0.54))
        case .favorites: ("star.fill", .yellow)
        case .missing: ("key.fill", .orange)
        case .warranty: ("checkmark.shield.fill", .green)
        case .homeKit: ("house.fill", .blue)
        case .matter: ("circle.hexagongrid.fill", .indigo)
        case .serial: ("barcode", .blue)
        case .duplicates: ("square.on.square", .purple)
        case .maintenance: ("wrench.fill", .orange)
        case .offline: ("wifi.slash", .red)
        case .battery: ("battery.25", .orange)
        case .room(let name): Self.look(room: name)
        }
    }

    private static func look(room: String) -> (String, Color) {
        let name = room.lowercased(with: Locale(identifier: "tr_TR"))
        let known: [(words: [String], symbol: String, color: Color)] = [
            (["salon", "oturma"], "sofa.fill", .orange), (["mutfak"], "fork.knife", .red),
            (["çocuk", "bebek"], "teddybear.fill", .pink), (["yatak"], "bed.double.fill", .indigo),
            (["giriş", "antre", "koridor", "hol"], "door.left.hand.closed", .brown),
            (["ofis", "çalışma"], "desktopcomputer", .blue), (["banyo", "tuvalet"], "shower.fill", .cyan),
            (["bahçe"], "tree.fill", .green), (["balkon", "teras"], "sun.max.fill", .yellow), (["garaj"], "car.fill", .gray)
        ]
        let match = known.first { entry in entry.words.contains { name.contains($0) } }
        return match.map { ($0.symbol, $0.color) } ?? ("square.split.bottomrightquarter.fill", .gray)
    }

    func filter(_ items: [Accessory]) -> (Accessory) -> Bool {
        switch self {
        case .all: return { _ in true }
        case .favorites: return { $0.isFavorite }
        case .missing: return { $0.setupCode.isEmpty }
        case .warranty: return { $0.warrantySoon }
        case .homeKit: return { $0.ecosystem == .homeKit && !$0.setupCode.isEmpty }
        case .matter: return { $0.ecosystem == .matter && !$0.setupCode.isEmpty }
        case .serial: return { $0.effectiveSerial.isEmpty }
        case .duplicates:
            let ids = Inventory.duplicates(items)
            return { ids.contains($0.uuid) }
        case .maintenance: return { $0.maintenanceSoon }
        case .offline: return { $0.online == false }
        case .battery: return { ($0.batteryLevel ?? 100) <= 20 }
        case .room(let name): return { $0.roomTitle == name }
        }
    }
}
