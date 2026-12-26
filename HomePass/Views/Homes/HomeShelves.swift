#if PREVIEW_INVENTORY && targetEnvironment(simulator)
import SwiftUI

// 2. Smart groups and lists, after Passwords and Reminders.
struct HomeShelves: View {
    let items: [Accessory]
    @State private var shelf: HomeShelf?
    @State private var search = ""

    private let shelves: [HomeShelf] = [.all, .favorites, .missing, .warranty, .homeKit, .matter]

    var body: some View {
        ScrollViewReader { proxy in
            list.onAppear {
                // Simulator capture of the lower half.
                if UserDefaults.standard.bool(forKey: "homeBottom") { proxy.scrollTo("end", anchor: .bottom) }
            }
        }
    }

    private var list: some View {
        List {
            if search.isEmpty {
                Section {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                        ForEach(shelves, id: \.self) { card($0) }
                    }
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                }
                Section("Odalar") {
                    ForEach(HomeStyle.rooms(items), id: \.self) { room in
                        NavigationLink(value: HomeShelf.room(room)) {
                            row(room, HomeStyle.symbol(room: room), HomeStyle.color(room: room),
                                detail: "\(items.filter { $0.roomTitle == room }.count)")
                        }
                    }
                }.headerProminence(.increased)
                Section {
                    NavigationLink { InventoryReport(items: items) } label: {
                        row("Harcama ve Envanter", "chart.bar.fill", .indigo)
                    }
                    NavigationLink { MovingList() } label: {
                        row("Taşınma Listesi", "shippingbox.fill", .brown)
                    }.id("end")
                }
            } else {
                ForEach(items.filter { ($0.name + $0.room + $0.setupCode + $0.manufacturer).localizedStandardContains(search) }) { item in
                    NavigationLink(value: item) { AccessoryRow(accessory: item) }
                }
            }
        }
        .listSectionSpacing(24)
        .contentMargins(.top, 6, for: .scrollContent)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Cihaz, oda veya kod")
        .navigationTitle("HomePass")
        .navigationDestination(item: $shelf) { InventoryGroup(title: $0.title, includes: $0.includes) }
    }

    private func card(_ value: HomeShelf) -> some View {
        Button { shelf = value } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    Image(systemName: value.symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 38, height: 38).background(value.color.gradient, in: Circle())
                    Spacer()
                    Text("\(items.filter(value.includes).count)")
                        .font(.system(.title, design: .rounded, weight: .bold)).contentTransition(.numericText())
                }
                Text(value.title).font(.headline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }.homeCard(14, radius: 24)
        }.buttonStyle(.plain)
    }

    private func row(_ title: String, _ symbol: String, _ color: Color, detail: String? = nil) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 32, height: 32).background(color.gradient, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(title)
            Spacer()
            if let detail { Text(detail).foregroundStyle(.secondary).monospacedDigit() }
        }.padding(.vertical, 3)
    }
}
#endif
