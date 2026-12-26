#if PREVIEW_INVENTORY && targetEnvironment(simulator)
import SwiftData
import SwiftUI

// Candidate home screens. Simulator previews only; the chosen one replaces Overview.
struct HomeCandidate: View {
    let number: Int
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }, sort: \Accessory.name) private var items: [Accessory]
    @State private var importing = false
    @State private var mode: AddAccessoryFlow.Mode?

    var body: some View {
        NavigationStack {
            screen
                .defaultScrollAnchor(UserDefaults.standard.bool(forKey: "homeBottom") ? .bottom : .top)
                .toolbarTitleDisplayMode(.inlineLarge)
                .navigationDestination(for: Accessory.self) { AccessoryDetailView(accessory: $0) }
                .navigationDestination(for: HomeShelf.self) { shelf in
                    InventoryGroup(title: shelf.title, includes: shelf.includes)
                }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) { AddMenu(mode: $mode, importing: $importing) }
                }
        }
        .sheet(isPresented: $importing) { HomePicker() }
        .sheet(item: $mode) { AddAccessoryFlow(mode: $0) }
    }

    @ViewBuilder private var screen: some View {
        switch number {
        case 1: HomeTiles(items: items) { mode = .scan }
        case 2: HomeShelves(items: items)
        case 3: HomeSummary(items: items) { mode = .scan }
        case 4: HomeToday(items: items, mode: $mode, importing: $importing)
        default: HomePasses(items: items) { mode = .scan }
        }
    }
}

struct AddMenu: View {
    @Binding var mode: AddAccessoryFlow.Mode?
    @Binding var importing: Bool

    var body: some View {
        Menu {
            Button("Etiket tara", systemImage: "qrcode.viewfinder") { mode = .scan }
            Button("Apple Ev’den aktar", systemImage: "house") { importing = true }
            Button("Elle ekle", systemImage: "keyboard") { mode = .manual }
        } label: {
            Label("Ekle", systemImage: "plus")
        }
    }
}

enum HomeShelf: Hashable {
    case all, favorites, missing, warranty, homeKit, matter, room(String)

    var title: String {
        switch self {
        case .all: "Tümü"
        case .favorites: "Favoriler"
        case .missing: "Kodu Eksik"
        case .warranty: "Garantisi Bitiyor"
        case .homeKit: "HomeKit"
        case .matter: "Matter"
        case .room(let name): name
        }
    }

    var symbol: String {
        switch self {
        case .all: "tray.full.fill"
        case .favorites: "star.fill"
        case .missing: "key.fill"
        case .warranty: "checkmark.shield.fill"
        case .homeKit: "house.fill"
        case .matter: "circle.hexagongrid.fill"
        case .room(let name): HomeStyle.symbol(room: name)
        }
    }

    var color: Color {
        switch self {
        case .all: HomeStyle.brand
        case .favorites: .yellow
        case .missing: .orange
        case .warranty: .green
        case .homeKit: .blue
        case .matter: .indigo
        case .room(let name): HomeStyle.color(room: name)
        }
    }

    var includes: (Accessory) -> Bool {
        switch self {
        case .all: { _ in true }
        case .favorites: { $0.isFavorite }
        case .missing: { $0.setupCode.isEmpty }
        case .warranty: { $0.warrantySoon }
        case .homeKit: { $0.ecosystem == .homeKit && !$0.setupCode.isEmpty }
        case .matter: { $0.ecosystem == .matter && !$0.setupCode.isEmpty }
        case .room(let name): { $0.roomTitle == name }
        }
    }
}

enum HomeStyle {
    static let brand = Color(red: 0, green: 0.50, blue: 0.54)
    static let deep = Color(red: 0.043, green: 0.29, blue: 0.314)

    static func rooms(_ items: [Accessory]) -> [String] {
        Set(items.map(\.roomTitle)).sorted { $0.localizedCompare($1) == .orderedAscending }
    }

    static func symbol(room: String) -> String {
        let name = room.lowercased(with: Locale(identifier: "tr_TR"))
        let pairs = [("salon", "sofa.fill"), ("oturma", "sofa.fill"), ("mutfak", "fork.knife"), ("yatak", "bed.double.fill"),
                     ("çocuk", "teddybear.fill"), ("giriş", "door.left.hand.closed"), ("antre", "door.left.hand.closed"),
                     ("koridor", "door.left.hand.closed"), ("ofis", "desktopcomputer"), ("çalışma", "desktopcomputer"),
                     ("banyo", "shower.fill"), ("bahçe", "tree.fill"), ("balkon", "sun.max.fill"), ("garaj", "car.fill")]
        return pairs.first { name.contains($0.0) }?.1 ?? "square.split.bottomrightquarter.fill"
    }

    static func color(room: String) -> Color {
        switch symbol(room: room) {
        case "sofa.fill": .orange
        case "fork.knife": .red
        case "bed.double.fill": .indigo
        case "teddybear.fill": .pink
        case "desktopcomputer": .blue
        case "shower.fill": .cyan
        case "tree.fill": .green
        case "sun.max.fill": .yellow
        case "door.left.hand.closed": .brown
        default: .gray
        }
    }

    static func color(_ category: AccessoryCategory) -> Color {
        switch category {
        case .lightbulb, .switch, .programmableSwitch: .orange
        case .doorLock, .videoDoorbell, .ipCamera, .securitySystem, .door, .garageDoorOpener: .blue
        case .outlet: .green
        case .thermostat, .airConditioner, .heater, .fan, .airPurifier, .humidifier, .dehumidifier: .cyan
        case .sensor: .teal
        case .windowCovering, .window: .indigo
        case .homePod, .speaker, .appleTV, .television: .purple
        default: .gray
        }
    }

    // Deep enough for white text.
    static func pass(_ category: AccessoryCategory) -> [Color] {
        switch color(category) {
        case .orange: [Color(red: 0.95, green: 0.50, blue: 0.13), Color(red: 0.80, green: 0.31, blue: 0.05)]
        case .blue: [Color(red: 0.14, green: 0.48, blue: 0.95), Color(red: 0.05, green: 0.27, blue: 0.70)]
        case .green: [Color(red: 0.13, green: 0.64, blue: 0.40), Color(red: 0.03, green: 0.42, blue: 0.28)]
        case .cyan, .teal: [Color(red: 0.03, green: 0.58, blue: 0.63), Color(red: 0.02, green: 0.36, blue: 0.43)]
        case .indigo: [Color(red: 0.42, green: 0.40, blue: 0.92), Color(red: 0.24, green: 0.21, blue: 0.66)]
        case .purple: [Color(red: 0.62, green: 0.32, blue: 0.86), Color(red: 0.39, green: 0.15, blue: 0.62)]
        default: [Color(red: 0.36, green: 0.41, blue: 0.46), Color(red: 0.20, green: 0.24, blue: 0.29)]
        }
    }

    static func amount(_ value: Decimal) -> Double { NSDecimalNumber(decimal: value).doubleValue }
}

// The code, or dots when the user hides codes in settings.
struct HomeCode: View {
    let item: Accessory
    @AppStorage("maskPIN") private var mask = false
    var body: some View {
        if item.setupCode.isEmpty {
            Text("Kod yok").foregroundStyle(.orange)
        } else {
            Text(mask ? "•••-••-•••" : item.setupCode).monospacedDigit()
        }
    }
}

struct CopyButton: View {
    let item: Accessory
    var title = false
    @State private var copied = false

    var body: some View {
        Button {
            CodeClipboard.copy(item.setupCode)
            copied = true
        } label: {
            if title {
                Text(copied ? "Kopyalandı" : "Kopyala")
                    .font(.subheadline.weight(.bold)).foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 15).padding(.vertical, 7)
                    .background(Color(.tertiarySystemFill), in: Capsule())
            } else {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.body.weight(.medium)).foregroundStyle(Color.accentColor)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(copied ? "Kopyalandı" : "\(item.displayName) kodunu kopyala")
        .sensoryFeedback(.success, trigger: copied) { _, now in now }
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }
}

// A filled, app-icon-like tile for a device.
struct DeviceTile: View {
    let item: Accessory
    var size: CGFloat = 44

    var body: some View {
        if let data = item.devicePhoto, let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill().frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        } else {
            Image(systemName: item.category.symbolName).symbolVariant(.fill)
                .font(.system(size: size * 0.46, weight: .medium)).foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(HomeStyle.color(item.category).gradient,
                            in: RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        }
    }
}

extension View {
    func homeCard(_ padding: CGFloat = 18, radius: CGFloat = 26) -> some View {
        self.padding(padding)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    @ViewBuilder func homeCapsule(selected: Bool = false) -> some View {
        if #available(iOS 26, *) {
            glassEffect(selected ? .regular.tint(HomeStyle.brand).interactive() : .regular.interactive(), in: .capsule)
        } else {
            background(selected ? AnyShapeStyle(HomeStyle.brand) : AnyShapeStyle(.regularMaterial), in: Capsule())
        }
    }
}
#endif
