#if PREVIEW_INVENTORY && targetEnvironment(simulator)
import SwiftUI

// 1. Rooms and tiles, after Apple's Home app.
struct HomeTiles: View {
    let items: [Accessory]
    let scan: () -> Void
    @State private var kind = Kind.all
    @Environment(\.colorScheme) private var scheme

    private enum Kind: String, CaseIterable {
        case all = "Tümü", lights = "Işıklar", security = "Güvenlik", climate = "İklim", power = "Prizler"
        var symbol: String {
            switch self {
            case .all: "house.fill"
            case .lights: "lightbulb.fill"
            case .security: "lock.fill"
            case .climate: "fan.fill"
            case .power: "powerplug.fill"
            }
        }
        var color: Color {
            switch self {
            case .all: HomeStyle.brand
            case .lights: .orange
            case .security: .blue
            case .climate: .cyan
            case .power: .green
            }
        }
        func includes(_ item: Accessory) -> Bool {
            switch self {
            case .all: true
            case .lights: [.lightbulb, .switch, .programmableSwitch].contains(item.category)
            case .security: [.doorLock, .videoDoorbell, .ipCamera, .securitySystem, .door, .garageDoorOpener].contains(item.category)
            case .climate: [.sensor, .thermostat, .airConditioner, .heater, .fan, .airPurifier, .humidifier, .dehumidifier].contains(item.category)
            case .power: item.category == .outlet
            }
        }
    }

    var body: some View {
        let shown = items.filter(kind.includes)
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                chips.padding(.top, 8)
                ForEach(HomeStyle.rooms(shown), id: \.self) { room in
                    VStack(alignment: .leading, spacing: 12) {
                        NavigationLink(value: HomeShelf.room(room)) {
                            HStack(spacing: 5) {
                                Text(room).font(.title3.bold())
                                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.secondary)
                            }
                        }.buttonStyle(.plain)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                            ForEach(shown.filter { $0.roomTitle == room }) { tile($0) }
                        }
                    }
                }
            }.padding(.horizontal, 16).padding(.bottom, 24)
        }
        .background { wallpaper.ignoresSafeArea() }
        .navigationTitle("Evim")
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Kind.allCases, id: \.self) { choice in
                    let count = items.filter(choice.includes).count
                    if count > 0 {
                        Button { withAnimation(.snappy) { kind = choice } } label: {
                            HStack(spacing: 8) {
                                Image(systemName: choice.symbol).foregroundStyle(kind == choice ? Color.white : choice.color)
                                Text(choice.rawValue).fontWeight(.semibold)
                                Text("\(count)").monospacedDigit().opacity(0.6)
                            }
                            .font(.subheadline).foregroundStyle(kind == choice ? Color.white : Color.primary)
                            .padding(.horizontal, 15).padding(.vertical, 11)
                            .homeCapsule(selected: kind == choice)
                        }.buttonStyle(.plain)
                    }
                }
            }
        }.scrollClipDisabled()
    }

    // A saved code lights the tile up; a missing one leaves it dimmed.
    private func tile(_ item: Accessory) -> some View {
        let ready = !item.setupCode.isEmpty
        return NavigationLink(value: item) {
            HStack(spacing: 9) {
                Image(systemName: item.category.symbolName).symbolVariant(.fill)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(ready ? Color.white : Color.secondary)
                    .frame(width: 36, height: 36)
                    .background(ready ? AnyShapeStyle(HomeStyle.color(item.category).gradient) : AnyShapeStyle(Color(.tertiarySystemFill)), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.displayName).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Group {
                        if ready { HomeCode(item: item).foregroundStyle(.secondary) }
                        else { Text("Kod ekle").foregroundStyle(.orange) }
                    }.font(.footnote).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 11).padding(.trailing, 8).frame(height: 68)
            .background(ready ? AnyShapeStyle(scheme == .dark ? Color.white.opacity(0.14) : Color.white.opacity(0.92)) : AnyShapeStyle(.thinMaterial),
                        in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Kodu kopyala", systemImage: "doc.on.doc") { CodeClipboard.copy(item.setupCode) }.disabled(!ready)
            Button("Etiket tara", systemImage: "qrcode.viewfinder", action: scan)
        }
    }

    private var wallpaper: some View {
        let dark = scheme == .dark
        return LinearGradient(colors: dark ? [Color(red: 0.05, green: 0.27, blue: 0.30), Color(red: 0.03, green: 0.13, blue: 0.16), Color(red: 0.02, green: 0.07, blue: 0.09)]
                                           : [Color(red: 0.66, green: 0.88, blue: 0.88), Color(red: 0.84, green: 0.93, blue: 0.92), Color(red: 0.95, green: 0.92, blue: 0.87)],
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
#endif
