import SwiftData
import SwiftUI

struct AccessoryListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }, sort: \Accessory.name) private var accessories: [Accessory]

    @Namespace private var space
    @AppStorage("grid") private var grid = false
    @AppStorage("maskPIN") private var mask = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var path: [Accessory] = []
    @State private var searchText = ""
    @State private var addMode: AddAccessoryFlow.Mode?

    @State private var showHome = false
    @State private var filter = LibraryFilter.all
    @State private var serialItem: Accessory?
    @State private var pendingDelete: Accessory?

    private enum LibraryFilter: String, CaseIterable {
        case all = "Tümü", missing = "Kodu eksik", noSerial = "Seri numarası eksik", favorites = "Favoriler", linked = "Apple Ev", homeKit = "HomeKit", matter = "Matter", photos = "Fotoğraflı"
        func includes(_ a: Accessory) -> Bool {
            switch self {
            case .all: true
            case .missing: a.setupCode.isEmpty
            case .noSerial: a.effectiveSerial.isEmpty
            case .favorites: a.isFavorite
            case .linked: a.homeAccessoryID != nil
            case .homeKit: a.ecosystem == .homeKit && !a.setupCode.isEmpty
            case .matter: a.ecosystem == .matter && !a.setupCode.isEmpty
            case .photos: a.devicePhoto != nil || a.attachment != nil
            }
        }
    }

    private var filtered: [Accessory] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        let matching = accessories.filter(filter.includes)
        guard !query.isEmpty else { return matching }
        return matching.filter { $0.matches(query) }
    }

    private var sections: [(room: String, items: [Accessory])] {
        Dictionary(grouping: filtered) { [$0.homeName ?? "", $0.room].filter { !$0.isEmpty }.joined(separator: " · ") }
            .map { (room: $0.key, items: $0.value) }
            .sorted { lhs, rhs in
                // Odası olmayanlar en sona.
                if lhs.room.isEmpty != rhs.room.isEmpty { return !lhs.room.isEmpty }
                return lhs.room.localizedCompare(rhs.room) == .orderedAscending
            }
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if accessories.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle("Cihazlar")
            .toolbarTitleDisplayMode(.inlineLarge)
            .navigationDestination(for: Accessory.self) { accessory in
                AccessoryDetailView(accessory: accessory).zoom(accessory.uuid, in: space, enabled: !reduce)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Görünüm", selection: $grid.animation(reduce ? nil : .snappy)) {
                            Label("Liste", systemImage: "list.bullet").tag(false)
                            Label("Kartlar", systemImage: "square.grid.2x2").tag(true)
                        }
                        Picker("Göster", selection: $filter) {
                            ForEach(LibraryFilter.allCases, id: \.self) { Text($0.rawValue) }
                        }
                    } label: {
                        Label("Görünüm ve filtre", systemImage: "line.3.horizontal.decrease")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    addMenu
                }
            }
            .sheet(item: $serialItem) { item in SerialEditor(item: item) }
            .sheet(isPresented: $showHome) { HomePicker() }
            .confirmationDialog("Bu kayıt silinsin mi?", isPresented: Binding(
                get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }
            ), titleVisibility: .visible, presenting: pendingDelete) { item in
                Button("Sil", role: .destructive) { item.archive() }
            } message: { item in
                Text("\(item.displayName) Son Silinenler’e taşınır. 30 gün içinde geri yükleyebilirsin. Apple Ev etkilenmez.")
            }
            .sheet(item: $addMode) { mode in
                AddAccessoryFlow(mode: mode)
            }

        }
    }

    private var list: some View {
        List {
            if filter != .all {
                HStack {
                    Label(filter.rawValue, systemImage: "line.3.horizontal.decrease").foregroundStyle(.secondary)
                    Spacer()
                    Button("Tümünü göster") { filter = .all }.buttonStyle(.borderless)
                }.font(.subheadline)
            }
            if filtered.isEmpty {
                ContentUnavailableView("Eşleşen kayıt yok", systemImage: "magnifyingglass")
            }
            ForEach(sections, id: \.room) { section in
                Section(section.room.isEmpty ? "Oda atanmamış" : section.room) {
                    if grid {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 142), spacing: 12)], spacing: 12) {
                            ForEach(section.items) { item in
                                Button { if filter == .noSerial { serialItem = item } else { path.append(item) } } label: {
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack {
                                            ProductImage(item: item, size: 54)
                                            Spacer()
                                            if item.isFavorite { Image(systemName: "star.fill").foregroundStyle(.yellow) }
                                        }
                                        Text(item.displayName).font(.headline).lineLimit(2, reservesSpace: true)
                                        Text(item.setupCode.isEmpty ? "Kod eksik" : mask ? item.ecosystem.displayName : item.setupCode)
                                            .font(.caption.weight(.medium).monospacedDigit())
                                            .foregroundStyle(item.setupCode.isEmpty ? Color.orange : Color.secondary)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }.padding(16)
                                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                                }.buttonStyle(.plain).origin(item.uuid, in: space, enabled: !reduce)
                                .overlay(alignment: .bottomTrailing) {
                                    if !item.setupCode.isEmpty { CopyCodeButton(accessory: item).padding(2) }
                                }
                            }
                        }.padding(.vertical, 4).listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                            .transition(reduce ? .identity : .opacity.combined(with: .scale(scale: 0.96)))
                    } else {
                        ForEach(section.items) { row(for: $0) }
                            .onDelete { offsets in
                                if let index = offsets.first { pendingDelete = section.items[index] }
                            }
                    }
                }
            }
        }
        .animation(reduce ? nil : .snappy(duration: 0.28), value: filter)
        .sensoryFeedback(.selection, trigger: filter)
        .listSectionSpacing(18)
        .textCase(nil)
        .searchable(text: $searchText, prompt: "Ad, oda, kod…")

    }

    private func row(for accessory: Accessory) -> some View {
        Group {
            if filter == .noSerial {
                Button { serialItem = accessory } label: {
                    AccessoryRow(accessory: accessory, copies: false).contentShape(Rectangle())
                }.buttonStyle(.plain)
            } else {
                NavigationLink(value: accessory) { AccessoryRow(accessory: accessory) }
            }
        }
        .origin(accessory.uuid, in: space, enabled: !reduce)
        .swipeActions(edge: .leading) {
            Button {
                accessory.isFavorite.toggle()
                accessory.updatedAt = Date()
            } label: {
                Label(accessory.isFavorite ? "Favoriden çıkar" : "Favori",
                      systemImage: accessory.isFavorite ? "star.slash" : "star")
            }
            .tint(.yellow)
        }
        .contextMenu {
            Button {
                CodeClipboard.copy(accessory.setupCode)
            } label: {
                Label("Kodu kopyala", systemImage: "doc.on.doc")
            }.disabled(accessory.setupCode.isEmpty)
        }
    }

    private var addMenu: some View {
        Menu {
            Button("Apple Ev’den aktar", systemImage: "house") { showHome = true }
            Button {
                addMode = .scan
            } label: {
                Label("Kod tara", systemImage: "qrcode.viewfinder")
            }
            Button {
                addMode = .manual
            } label: {
                Label("Elle ekle", systemImage: "keyboard")
            }
        } label: {
            Label("Ekle", systemImage: "plus")

        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("İlk aksesuarını ekle", systemImage: "qrcode.viewfinder")
        } description: {
            Text("HomeKit veya Matter etiketini tara ya da fotoğraflarından seç.")
        } actions: {
            Button {
                addMode = .scan
            } label: {
                Label("Kod tara", systemImage: "qrcode.viewfinder")
            }
            .buttonStyle(.borderedProminent)
            Button("Apple Ev’den aktar") { showHome = true }
            Button("Elle ekle") {
                addMode = .manual
            }
        }
    }


}

struct AccessoryRow: View {
    let accessory: Accessory
    // Off where the whole row already sits inside a button.
    var copies = true
    @AppStorage("maskPIN") private var mask = false

    var body: some View {
        HStack(spacing: 12) {
            ProductImage(item: accessory)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Text(accessory.displayName)
                        .font(.headline)
                    if accessory.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.yellow)
                    }
                }
                Text([accessory.setupCode.isEmpty ? "Kod eksik" : mask ? accessory.ecosystem.displayName : accessory.setupCode, accessory.brand]
                    .filter { !$0.isEmpty }.joined(separator: " · "))
                    .lineLimit(2)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if accessory.setupCode.isEmpty {
                Image(systemName: "key.slash").foregroundStyle(.orange).accessibilityHidden(true)
            } else if copies {
                CopyCodeButton(accessory: accessory)
            }
        }
        .padding(.vertical, 5)
    }
}

struct CopyCodeButton: View {
    let accessory: Accessory
    @State private var copied = false

    var body: some View {
        Button {
            CodeClipboard.copy(accessory.setupCode)
            copied = true
        } label: {
            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .tint(.accentColor)
        .accessibilityLabel(copied ? "Kopyalandı" : "\(accessory.displayName) kodunu kopyala")
        .sensoryFeedback(.success, trigger: copied) { _, now in now }
        .task(id: copied) {
            guard copied else { return }
            do { try await Task.sleep(for: CodeClipboard.notice) } catch { return }
            copied = false
        }
    }
}

struct CategoryIcon: View {
    let symbol: String
    var size: CGFloat = 42

    init(category: AccessoryCategory, size: CGFloat = 42) {
        self.init(symbol: category.symbolName, size: size)
    }

    init(symbol: String, size: CGFloat = 42) {
        self.symbol = symbol
        self.size = size
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.45, weight: .medium))
            .foregroundStyle(Color.accentColor)
            .frame(width: size, height: size)
            .background(Color.accentColor.opacity(0.12), in: Circle())
    }
}

#Preview {
    AccessoryListView()
        .modelContainer(for: Accessory.self, inMemory: true)
}
