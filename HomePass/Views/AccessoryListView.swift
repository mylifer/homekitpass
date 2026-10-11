import SwiftData
import SwiftUI

struct AccessoryListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Accessory.name) private var accessories: [Accessory]

    @State private var searchText = ""
    @State private var addMode: AddAccessoryFlow.Mode?
    @State private var showSettings = false

    private var filtered: [Accessory] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return accessories }
        return accessories.filter { a in
            [a.name, a.room, a.manufacturer, a.model, a.setupCode, a.notes, a.category.displayName]
                .contains { $0.localizedStandardContains(query) }
        }
    }

    private var sections: [(room: String, items: [Accessory])] {
        Dictionary(grouping: filtered) { $0.room }
            .map { (room: $0.key, items: $0.value) }
            .sorted { lhs, rhs in
                // Odası olmayanlar en sona.
                if lhs.room.isEmpty != rhs.room.isEmpty { return !lhs.room.isEmpty }
                return lhs.room.localizedCompare(rhs.room) == .orderedAscending
            }
    }

    var body: some View {
        NavigationStack {
            Group {
                if accessories.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle("HomePass")
            .navigationDestination(for: Accessory.self) { accessory in
                AccessoryDetailView(accessory: accessory)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Label("Ayarlar", systemImage: "gearshape")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    addMenu
                }
            }
            .sheet(item: $addMode) { mode in
                AddAccessoryFlow(mode: mode)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
    }

    private var list: some View {
        List {
            let favorites = filtered.filter(\.isFavorite)
            if !favorites.isEmpty && searchText.isEmpty {
                Section("Favoriler") {
                    ForEach(favorites) { row(for: $0) }
                }
            }
            ForEach(sections, id: \.room) { section in
                Section(section.room.isEmpty ? "Oda atanmamış" : section.room) {
                    ForEach(section.items) { row(for: $0) }
                        .onDelete { offsets in
                            delete(offsets.map { section.items[$0] })
                        }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Ad, oda, kod…")
        .overlay {
            if filtered.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
    }

    private func row(for accessory: Accessory) -> some View {
        NavigationLink(value: accessory) {
            AccessoryRow(accessory: accessory)
        }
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
                UIPasteboard.general.string = accessory.setupCode
            } label: {
                Label("Kodu kopyala", systemImage: "doc.on.doc")
            }
        }
    }

    private var addMenu: some View {
        Menu {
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
        } primaryAction: {
            addMode = .scan
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Henüz aksesuar yok", systemImage: "homekit")
        } description: {
            Text("Cihazınızın üzerindeki HomeKit veya Matter kodunu tarayarak saklayın. Kartı kaybetseniz bile kod her zaman yanınızda olur.")
        } actions: {
            Button {
                addMode = .scan
            } label: {
                Label("Kod tara", systemImage: "qrcode.viewfinder")
            }
            .buttonStyle(.borderedProminent)
            Button("Elle ekle") {
                addMode = .manual
            }
        }
    }

    private func delete(_ items: [Accessory]) {
        for item in items {
            modelContext.delete(item)
        }
    }
}

struct AccessoryRow: View {
    let accessory: Accessory

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(category: accessory.category)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(accessory.displayName)
                        .font(.body.weight(.medium))
                    if accessory.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.yellow)
                    }
                }
                Text(accessory.setupCode)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if accessory.setupPayload != nil {
                Image(systemName: "qrcode")
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 2)
    }
}

struct CategoryIcon: View {
    let category: AccessoryCategory
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: category.symbolName)
            .font(.system(size: size * 0.45, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
    }
}

#Preview {
    AccessoryListView()
        .modelContainer(for: Accessory.self, inMemory: true)
}
