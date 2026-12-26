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
            home.tabItem { Label("Ana Sayfa", systemImage: "house.fill") }.tag(0)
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

private extension VaultTabs {
    @ViewBuilder var home: some View {
        #if PREVIEW_INVENTORY && targetEnvironment(simulator)
        let candidate = UserDefaults.standard.integer(forKey: "homeCandidate")
        if candidate > 0 { HomeCandidate(number: candidate) } else { Overview(tab: $tab) }
        #else
        Overview(tab: $tab)
        #endif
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

private struct Overview: View {
    @Binding var tab: Int
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }, sort: \Accessory.updatedAt, order: .reverse)
    private var items: [Accessory]
    @AppStorage("autoDate") private var autoDate = 0.0
    @AppStorage("autoFailed") private var autoFailed = false
    @AppStorage("lastBackup") private var lastBackup = 0.0
    @AppStorage("showFavs") private var showFavs = true
    @AppStorage("showRecent") private var showRecent = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var appeared = false
    @State private var importing = false
    @State private var mode: AddAccessoryFlow.Mode?
    @Namespace private var space

    private var count: Int { items.filter { !$0.setupCode.isEmpty }.count }
    private var progress: Double { Double(count) / Double(max(1, items.count)) }
    private var rooms: [String] { Set(items.map(\.roomTitle)).sorted() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    hero
                    if items.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("İlk cihazını ekle").font(.title2.bold())
                            Text("Apple Ev’den cihazlarını getir. Etiketleri şimdi veya daha sonra tarayabilirsin.")
                                .foregroundStyle(.secondary)
                            Button("Apple Ev’den aktar", systemImage: "house") { importing = true }
                            Button("Elle ekle", systemImage: "keyboard") { mode = .manual }
                        }.padding(22).vaultGlass()
                    } else {
                        if let latest = items.first, autoFailed || latest.updatedAt.timeIntervalSince1970 > max(lastBackup, autoDate) {
                            Button { tab = 3 } label: {
                                Label(autoFailed ? "Otomatik yedekleme başarısız" : max(lastBackup, autoDate) == 0 ? "İlk parolalı yedeğini oluştur" : "Yedeklenmemiş değişiklikler var",
                                      systemImage: "externaldrive.badge.exclamationmark")
                                    .font(.subheadline.weight(.medium))
                            }
                        }
                        if showFavs { strip("Favoriler", items.filter(\.isFavorite), favorite: true) }
                        Text("Kontrol listesi").font(.title2.bold())
                        HealthLinks(items: items)
                        Text("Odalar").font(.title2.bold())
                        VStack(spacing: 16) {
                            ForEach(rooms, id: \.self) { room in
                                let group = items.filter { $0.roomTitle == room }
                                NavigationLink {
                                    InventoryGroup(title: room) { $0.roomTitle == room }
                                } label: {
                                    HStack {
                                        Image(systemName: "door.left.hand.closed").foregroundStyle(Color.accentColor)
                                        Text(room)
                                        Spacer()
                                        Text("\(group.count)").foregroundStyle(.secondary)
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                    }
                                }.buttonStyle(.plain)
                                if room != rooms.last { Divider() }
                            }
                        }.padding(20).vaultGlass()
                        if showRecent { strip("Son güncellenenler", Array(items.prefix(6)), favorite: false) }
                        NavigationLink { InventoryReport(items: items) } label: {
                            Label("Harcama ve envanter raporu", systemImage: "chart.bar.fill")
                        }
                        NavigationLink { MovingList() } label: {
                            Label("Taşınma listesi", systemImage: "shippingbox")
                        }
                    }
                }.padding().frame(maxWidth: 760).frame(maxWidth: .infinity)
            }
            .background(LinearGradient(colors: [.cyan.opacity(0.12), Color(.systemGroupedBackground)],
                                       startPoint: .topLeading, endPoint: .center).ignoresSafeArea())
            .navigationTitle("HomePass")
            .toolbar { Button("Apple Ev", systemImage: "house.badge.plus") { importing = true } }
            .sheet(isPresented: $importing) { HomePicker() }
            .sheet(item: $mode) { AddAccessoryFlow(mode: $0) }
            .onAppear { withAnimation(reduce ? nil : .smooth(duration: 0.68)) { appeared = true } }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 18) {
                ZStack {
                    Circle().stroke(.white.opacity(0.18), lineWidth: 8)
                    Circle().trim(from: 0, to: appeared ? progress : 0)
                        .stroke(AngularGradient(colors: [.cyan, .mint, .white], center: .center),
                                style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90))
                    Text(progress, format: .percent.precision(.fractionLength(0)))
                        .font(.title3.bold().monospacedDigit()).minimumScaleFactor(0.6).lineLimit(1)
                        .contentTransition(.numericText())
                }.frame(width: 82, height: 82)
                VStack(alignment: .leading, spacing: 5) {
                    Text("\(items.count) cihaz").font(.title.bold()).contentTransition(.numericText())
                    Text("\(count) kurulum kodu kayıtlı").font(.subheadline).foregroundStyle(.white.opacity(0.85))
                }
                Spacer(minLength: 0)
            }
            Button { mode = .scan } label: {
                Label("Etiket tara", systemImage: "qrcode.viewfinder")
                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 13)
                    .background(.white.opacity(0.17), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.24)))
            }
        }
        .foregroundStyle(.white).padding(24)
        .background(LinearGradient(colors: [Color(red: 0.03,green: 0.14,blue: 0.32), Color(red: 0,green: 0.35,blue: 0.61), Color(red: 0,green: 0.50,blue: 0.51)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 32))
        .shadow(color: .blue.opacity(0.16), radius: 14, y: 7)
        .opacity(appeared || reduce ? 1 : 0.15)
        .offset(y: appeared || reduce ? 0 : 14)
        .animation(reduce ? nil : .smooth, value: progress)
    }

    @ViewBuilder private func strip(_ title: String, _ devices: [Accessory], favorite: Bool) -> some View {
        if !devices.isEmpty {
            Text(title).font(.title2.bold())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(devices) { item in
                        NavigationLink {
                            AccessoryDetailView(accessory: item).zoom(item.uuid, in: space, enabled: favorite && !reduce)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                ProductImage(item: item)
                                Text(item.displayName).font(.headline).lineLimit(1)
                                Text(item.roomTitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }.frame(width: 134, alignment: .leading).padding(16).vaultGlass()
                        }.buttonStyle(.plain).origin(item.uuid, in: space, enabled: favorite && !reduce)
                    }
                }.padding(.vertical, 4)
            }.scrollClipDisabled().transition(reduce ? .identity : .opacity.combined(with: .move(edge: .leading)))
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
                    AccessoryRow(accessory: item)
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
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
}

private struct HealthLinks: View {
    let items: [Accessory]
    var body: some View {
        let duplicates = Inventory.duplicates(items)
        VStack(spacing: 16) {
            link("Kurulum kodu eksik", "key", .orange) { $0.setupCode.isEmpty }
            link("Seri numarası eksik", "barcode", .blue, editSerial: true) { $0.effectiveSerial.isEmpty }
            link("Olası tekrarlar", "square.on.square", .purple) { duplicates.contains($0.uuid) }
            link("Garanti · 30 gün", "shield", .teal) { $0.warrantySoon }
            link("Bakım · 7 gün veya gecikmiş", "wrench", .orange) { $0.maintenanceSoon }
            if items.contains(where: { $0.checkedAt != nil }) {
                link("Son kontrolde çevrimdışı", "wifi.slash", .red) { $0.online == false }
                link("Son kontrolde düşük pil", "battery.25", .orange) { ($0.batteryLevel ?? 100) <= 20 }
                Text("Güncellemek için Apple Ev → Bağlı kayıtları güncelle").font(.caption).foregroundStyle(.secondary)
            }
        }.padding(20).vaultGlass()
    }

    private func link(_ title: String, _ icon: String, _ color: Color, editSerial: Bool = false, _ check: @escaping (Accessory) -> Bool) -> some View {
        NavigationLink {
            InventoryGroup(title: title, editSerial: editSerial, includes: check)
        } label: {
            HStack {
                Image(systemName: icon).frame(width: 24).foregroundStyle(color)
                Text(title)
                Spacer()
                Text("\(items.filter(check).count)").monospacedDigit().foregroundStyle(.secondary)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
        }.buttonStyle(.plain)
    }
}
