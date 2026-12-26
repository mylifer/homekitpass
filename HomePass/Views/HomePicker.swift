import HomeKit
import SwiftData
import SwiftUI

@MainActor
final class HomeLibrary: NSObject, ObservableObject, HMHomeManagerDelegate {
    @Published var devices: [HomeDevice] = []
    @Published var loaded = false
    @Published var denied = false
    private var manager: HMHomeManager?

    private var target: UUID?
    private var session = UUID()
    private var queue: [(UUID, HMCharacteristic)] = []
    private var active: UUID?
    private var attempted = Set<UUID>()

    func start(only id: UUID? = nil) {
        if manager != nil, target == id { return }
        stop()
        target = id
        let manager = HMHomeManager()
        self.manager = manager
        manager.delegate = self
    }

    func stop() {
        session = UUID()
        manager?.delegate = nil
        manager = nil
        queue.removeAll()
        attempted.removeAll()
        active = nil
        devices = []
        loaded = false
        denied = false
    }

    nonisolated func homeManager(_ manager: HMHomeManager, didUpdate status: HMHomeManagerAuthorizationStatus) {
        let source = ObjectIdentifier(manager)
        Task { @MainActor [weak self] in
            guard let self, let current = self.manager, ObjectIdentifier(current) == source else { return }
            self.checkAccess(current)
        }
    }

    private func checkAccess(_ manager: HMHomeManager) {
        let status = manager.authorizationStatus
        denied = status.contains(.restricted) || (status.contains(.determined) && !status.contains(.authorized))
        if denied {
            session = UUID()
            active = nil
            attempted.removeAll()
            queue.removeAll()
            devices = []
            loaded = false
        }
    }

    nonisolated func homeManagerDidUpdateHomes(_ manager: HMHomeManager) {
        let source = ObjectIdentifier(manager)
        Task { @MainActor [weak self] in
            guard let self, let current = self.manager, ObjectIdentifier(current) == source else { return }
            self.reload(current)
        }
    }

    private func reload(_ manager: HMHomeManager) {
        checkAccess(manager)
        guard !denied else { return }
        queue.removeAll()
        var snapshot = [HomeDevice]()
        var seen = Set<UUID>()
        for home in manager.homes {
            for device in home.accessories {
                let id = device.uniqueIdentifier
                guard (target == nil || target == id), seen.insert(id).inserted else { continue }
                let field = device.services.first { $0.serviceType == HMServiceTypeAccessoryInformation }?
                    .characteristics.first { $0.characteristicType == HMCharacteristicTypeSerialNumber }
                let serial = SerialReader.homeValue(field?.value)
                if serial.isEmpty, let field, device.isReachable, !attempted.contains(id),
                   field.properties.contains(HMCharacteristicPropertyReadable) {
                    queue.append((id, field))
                }
                let battery = device.services.lazy.flatMap { $0.characteristics }.first {
                    $0.characteristicType == HMCharacteristicTypeBatteryLevel
                }
                let percent = (battery?.value as? NSNumber)?.intValue
                snapshot.append(HomeDevice(id: id, home: home.name, name: device.name,
                    room: device.room?.name ?? "", manufacturer: device.manufacturer ?? "",
                    model: device.model ?? "", serial: serial, firmware: device.firmwareVersion ?? "",
                    category: Self.category(device.category.categoryType), reachable: device.isReachable,
                    battery: percent.flatMap { (0...100).contains($0) ? $0 : nil }))
            }
        }
        devices = snapshot.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        loaded = true
        readNext()
    }

    // HomeKit controls the callback queue. Hop before touching observable state.
    private nonisolated static func completion(_ library: HomeLibrary, session: UUID, id: UUID,
                                               field: HMCharacteristic) -> (Error?) -> Void {
        { [weak library, weak field] error in
            let succeeded = error == nil
            Task { @MainActor in
                guard let library, library.session == session, library.active == id, !library.denied else { return }
                library.active = nil
                if succeeded, let field {
                    let value = SerialReader.homeValue(field.value)
                    if !value.isEmpty, let index = library.devices.firstIndex(where: { $0.id == id }),
                       library.devices[index].serial.isEmpty {
                        var updated = library.devices
                        updated[index].serial = value
                        library.devices = updated
                    }
                }
                library.readNext()
            }
        }
    }

    private func readNext() {
        guard !denied, active == nil, let (id, field) = queue.popLast() else { return }
        active = id
        attempted.insert(id)
        field.readValue(completionHandler: Self.completion(self, session: session, id: id, field: field))
    }

    private static func category(_ type: String) -> AccessoryCategory {
        switch type {
        case HMAccessoryCategoryTypeLightbulb: .lightbulb
        case HMAccessoryCategoryTypeOutlet: .outlet
        case HMAccessoryCategoryTypeSwitch: .switch
        case HMAccessoryCategoryTypeSensor: .sensor
        case HMAccessoryCategoryTypeDoorLock: .doorLock
        case HMAccessoryCategoryTypeThermostat: .thermostat
        case HMAccessoryCategoryTypeFan: .fan
        case HMAccessoryCategoryTypeBridge: .bridge
        case HMAccessoryCategoryTypeWindowCovering: .windowCovering
        case HMAccessoryCategoryTypeIPCamera: .ipCamera
        case HMAccessoryCategoryTypeVideoDoorbell: .videoDoorbell
        case HMAccessoryCategoryTypeAirPurifier: .airPurifier
        case HMAccessoryCategoryTypeAirConditioner: .airConditioner
        case HMAccessoryCategoryTypeGarageDoorOpener: .garageDoorOpener
        default: .unknown
        }
    }
}

struct HomePicker: View {
    var current: UUID?
    var onPick: ((HomeDevice) -> Void)?
    @StateObject private var library = HomeLibrary()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }) private var accessories: [Accessory]
    @State private var selected = Set<UUID>()
    @State private var search = ""
    @State private var confirmingRefresh = false
    @State private var failed = false

    private var visible: [HomeDevice] {
        library.devices.filter { device in
            search.isEmpty || [device.home, device.room, device.name, device.model, device.manufacturer, device.serial]
                .contains { $0.localizedStandardContains(search) }
        }
    }

    private func linked(_ id: UUID) -> Bool {
        id != current && accessories.contains { $0.homeAccessoryID == id }
    }

    var body: some View {
        NavigationStack {
            Group {
                if library.denied {
                    ContentUnavailableView {
                        Label("Ev erişimi kapalı", systemImage: "house")
                    } description: {
                        Text("Ayarlar → Gizlilik ve Güvenlik → HomeKit bölümünden HomePass’e izin verin.")
                    } actions: {
                        Button("Ayarları aç") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
                    }
                } else if !library.loaded {
                    ProgressView("Evler okunuyor…")
                } else if library.devices.isEmpty {
                    ContentUnavailableView("Aksesuar bulunamadı", systemImage: "house", description: Text("Önce Apple Ev’e bir cihaz ekleyin."))
                } else {
                    deviceList
                }
            }
            .navigationTitle("Apple Ev")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                if onPick == nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Ekle (\(selected.count))", action: add).disabled(selected.isEmpty || library.denied)
                    }
                }
            }
            .task { library.start() }
            .onDisappear { library.stop() }
            .confirmationDialog("Bağlı kayıtlar güncellensin mi?", isPresented: $confirmingRefresh, titleVisibility: .visible) {
                Button("Apple Ev’den güncelle") { refreshLinks() }
            } message: {
                Text("Listede görünen bağlı cihazların adı, evi, odası ve mevcut ürün bilgileri Apple Ev’den yeniden alınır. Özel adlar değişebilir. Kodlar, fotoğraflar ve notlar korunur.")
            }
            .alert("Aksesuarlar kaydedilemedi", isPresented: $failed) { Button("Tamam") {} }
        }
    }

    private var deviceList: some View {
        List {
            Section {
                Text(onPick == nil
                     ? "Apple Ev kurulum kodlarını paylaşmaz. Cihazları ekleyip etiketlerini daha sonra tarayabilirsin. Mevcut bir kayıt için Düzenle’yi kullan."
                     : "Seçtiğin cihazın bilgileri boş alanlara eklenir. Apple Ev’de hiçbir şey değişmez.")
                    .font(.footnote).foregroundStyle(.secondary)
                if onPick == nil {
                    if visible.contains(where: { linked($0.id) }) {
                        Button("Bağlı kayıtları güncelle", systemImage: "arrow.triangle.2.circlepath") { confirmingRefresh = true }
                    }
                    Button("Görünenleri seç") {
                        selected.formUnion(visible.filter { !linked($0.id) }.map(\.id))
                    }
                    if !selected.isEmpty { Button("Seçimi temizle") { selected.removeAll() } }
                }
            }
            ForEach(Set(visible.map(\.home)).sorted(), id: \.self) { home in
                Section(home) {
                    ForEach(visible.filter { $0.home == home }) { item in
                        row(item)
                    }
                }
            }
        }.searchable(text: $search, prompt: "Ev, oda, cihaz veya model")
    }

    private func row(_ item: HomeDevice) -> some View {
        Button {
            if let onPick { onPick(item); dismiss() }
            else if !selected.insert(item.id).inserted { selected.remove(item.id) }
        } label: {
            HStack(spacing: 12) {
                CategoryIcon(category: item.category)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name).font(.headline)
                    Text([item.room, item.manufacturer, item.model].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(.secondary)
                    if !item.serial.isEmpty { Text("S/N · " + item.serial).font(.caption) }
                    if let battery = item.battery { Text("Pil · %\(battery)").font(.caption) }
                    if !item.reachable { Text("Çevrimdışı").font(.caption).foregroundStyle(.secondary) }
                }
                Spacer()
                if linked(item.id) { Text("Kayıtlı").font(.caption) }
                else if onPick == nil {
                    Image(systemName: selected.contains(item.id) ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(Color.accentColor)
                } else if current == item.id { Image(systemName: "link") }
            }
        }.buttonStyle(.plain).disabled(linked(item.id))
    }

    private func refreshLinks() {
        guard library.loaded, !library.denied else { return }
        let snapshot = visible
        HomeRefresh.apply(snapshot, to: accessories)
        do { try context.save(); dismiss() }
        catch { context.rollback(); failed = true }
    }

    private func add() {
        for item in library.devices where selected.contains(item.id) && !linked(item.id) {
            var draft = AccessoryDraft()
            draft.link(item)
            let accessory = Accessory(name: item.name, setupCode: "")
            draft.apply(to: accessory)
            context.insert(accessory)
        }
        do { try context.save(); dismiss() }
        catch { context.rollback(); failed = true }
    }
}
