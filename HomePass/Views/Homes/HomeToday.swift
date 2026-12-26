#if PREVIEW_INVENTORY && targetEnvironment(simulator)
import SwiftUI

// 4. One thing to do and codes one tap away, after the App Store.
struct HomeToday: View {
    let items: [Accessory]
    @Binding var mode: AddAccessoryFlow.Mode?
    @Binding var importing: Bool

    var body: some View {
        let missing = items.filter { $0.setupCode.isEmpty }
        let favorites = items.filter { $0.isFavorite && !$0.setupCode.isEmpty }
        let ready = favorites + items.filter { !$0.isFavorite && !$0.setupCode.isEmpty }
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                if let next = missing.first { feature(next, count: missing.count) }
                VStack(alignment: .leading, spacing: 12) {
                    header("Kodların", shelf: .all)
                    codes(ready)
                }
                VStack(alignment: .leading, spacing: 12) {
                    header("Odalar", shelf: nil)
                    rooms
                }
                if let item = items.first(where: \.warrantySoon) { warranty(item) }
            }.padding(.bottom, 24)
        }
        .navigationTitle("Bugün")
    }

    private func header(_ text: String, shelf: HomeShelf?) -> some View {
        HStack {
            Text(text).font(.title2.bold())
            Spacer()
            if let shelf { NavigationLink("Tümü", value: shelf) }
        }.padding(.horizontal, 16)
    }

    private func feature(_ item: Accessory, count: Int) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [Color(red: 0, green: 0.66, blue: 0.64), HomeStyle.deep], startPoint: .topTrailing, endPoint: .bottomLeading)
                Circle().fill(.white.opacity(0.08)).frame(width: 300).offset(x: 130, y: -90)
                Circle().fill(.white.opacity(0.08)).frame(width: 200).offset(x: 180, y: -140)
                Image(systemName: item.category.symbolName).symbolVariant(.fill)
                    .font(.system(size: 132, weight: .regular)).foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 18, y: 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).padding(.top, 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sıradaki").font(.subheadline.weight(.semibold)).opacity(0.8)
                    Text(item.displayName).font(.largeTitle.bold()).lineLimit(2).minimumScaleFactor(0.8)
                    Text("Kurulum kodu henüz kayıtlı değil.").font(.subheadline).opacity(0.85)
                }.foregroundStyle(.white).padding(20)
            }.frame(height: 340)
            HStack(spacing: 12) {
                DeviceTile(item: item, size: 46)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(count) cihaz kod bekliyor").font(.subheadline.weight(.semibold))
                    Text("Etiketini kameraya göster").font(.footnote).foregroundStyle(.white.opacity(0.75))
                }.foregroundStyle(.white)
                Spacer(minLength: 0)
                Button { mode = .scan } label: {
                    Text("Tara").font(.subheadline.bold()).foregroundStyle(HomeStyle.deep)
                        .padding(.horizontal, 20).padding(.vertical, 8).background(.white, in: Capsule())
                }.buttonStyle(.plain)
            }.padding(16).background(HomeStyle.deep.opacity(0.94))
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(0.16), radius: 18, y: 10)
        .padding(.horizontal, 16).padding(.top, 8)
    }

    private func codes(_ list: [Accessory]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHGrid(rows: Array(repeating: GridItem(.fixed(76), spacing: 0), count: min(3, max(1, list.count))), spacing: 14) {
                ForEach(list) { item in
                    HStack(spacing: 14) {
                        NavigationLink(value: item) {
                            HStack(spacing: 14) {
                                DeviceTile(item: item, size: 58)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.displayName).font(.body.weight(.medium)).lineLimit(1)
                                    HomeCode(item: item).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        CopyButton(item: item, title: true)
                    }
                    .overlay(alignment: .bottom) { Rectangle().fill(Color(.separator)).frame(height: 0.5).padding(.leading, 72).offset(y: 9) }
                    .containerRelativeFrame(.horizontal) { width, _ in width - 40 }
                }
            }.scrollTargetLayout()
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
    }

    private var rooms: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(HomeStyle.rooms(items), id: \.self) { room in
                    NavigationLink(value: HomeShelf.room(room)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Image(systemName: HomeStyle.symbol(room: room)).font(.system(size: 28, weight: .medium)).foregroundStyle(HomeStyle.color(room: room))
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            Text(room).font(.headline).lineLimit(1)
                            Text("\(items.filter { $0.roomTitle == room }.count) cihaz").font(.subheadline).foregroundStyle(.secondary)
                        }
                        .padding(16).frame(width: 140, height: 132)
                        .background(HomeStyle.color(room: room).opacity(0.14), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }.buttonStyle(.plain)
                }
            }
        }.contentMargins(.horizontal, 16, for: .scrollContent)
    }

    private func warranty(_ item: Accessory) -> some View {
        NavigationLink(value: item) {
            HStack(spacing: 14) {
                DeviceTile(item: item, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Garanti \(item.daysUntil(item.warrantyEnd) ?? 0) gün sonra bitiyor").font(.headline)
                    Text(item.displayName).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
            }
            .padding(16).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }.buttonStyle(.plain).padding(.horizontal, 16)
    }
}
#endif
