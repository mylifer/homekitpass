#if PREVIEW_INVENTORY && targetEnvironment(simulator)
import SwiftUI

// 5. Favourite codes as passes that can be scanned from the screen, after Wallet.
struct HomePasses: View {
    let items: [Accessory]
    let scan: () -> Void
    @State private var current: UUID?

    var body: some View {
        let ready = items.filter { !$0.setupCode.isEmpty }
        let favorites = ready.filter(\.isFavorite)
        let passes = favorites.isEmpty ? Array(ready.prefix(5)) : favorites
        let missing = items.filter { $0.setupCode.isEmpty }
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 14) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(passes, id: \.uuid) { item in
                                NavigationLink(value: item) { HomePass(item: item) }.buttonStyle(.plain)
                                    .containerRelativeFrame(.horizontal) { width, _ in width - 56 }
                                    .scrollTransition(.interactive, axis: .horizontal) { view, phase in
                                        view.scaleEffect(phase.isIdentity ? 1 : 0.94)
                                    }
                            }
                        }.scrollTargetLayout()
                    }
                    .contentMargins(.horizontal, 28, for: .scrollContent)
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $current)
                    .scrollClipDisabled()
                    HStack(spacing: 7) {
                        ForEach(passes, id: \.uuid) { item in
                            Circle().fill(item.uuid == (current ?? passes.first?.uuid) ? Color.primary : Color.secondary.opacity(0.35))
                                .frame(width: 7, height: 7)
                        }
                    }.accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 10) {
                    if !missing.isEmpty {
                        Button(action: scan) {
                            HStack(spacing: 14) {
                                Image(systemName: "qrcode.viewfinder").font(.title2.weight(.medium)).foregroundStyle(.orange)
                                    .frame(width: 46, height: 46).background(.orange.opacity(0.15), in: Circle())
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("\(missing.count) cihazın kodu eksik").font(.headline)
                                    Text("Etiketlerini tara").font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
                            }.homeCard(14, radius: 24)
                        }.buttonStyle(.plain)
                    }
                    HStack {
                        Text("Tüm kodlar").font(.title3.bold())
                        Spacer()
                        NavigationLink("Tümü", value: HomeShelf.all)
                    }.padding(.horizontal, 4).padding(.top, 10)
                    VStack(spacing: 0) {
                        ForEach(ready) { item in
                            HStack(spacing: 12) {
                                NavigationLink(value: item) {
                                    HStack(spacing: 14) {
                                        DeviceTile(item: item, size: 42)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(item.displayName).font(.body.weight(.medium)).lineLimit(1)
                                            HomeCode(item: item).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                                        }.layoutPriority(1)
                                        Spacer(minLength: 0)
                                        Text(item.roomTitle).font(.subheadline).foregroundStyle(.tertiary).lineLimit(1)
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                CopyButton(item: item)
                            }.padding(.leading, 14).padding(.trailing, 4).padding(.vertical, 9)
                            if item.id != ready.last?.id { Divider().padding(.leading, 70) }
                        }
                    }.background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                }.padding(.horizontal, 16)
            }.padding(.top, 12).padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Kodlarım")
    }
}

private struct HomePass: View {
    let item: Accessory
    @AppStorage("maskPIN") private var mask = false
    @State private var code: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label(item.ecosystem.displayName, systemImage: item.ecosystem == .matter ? "circle.hexagongrid.fill" : "house.fill")
                Spacer()
                Text(item.roomTitle).opacity(0.85)
            }.font(.subheadline.weight(.semibold))
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.displayName).font(.title.bold()).lineLimit(2).minimumScaleFactor(0.8)
                    if !item.manufacturer.isEmpty { Text(item.manufacturer).font(.subheadline).opacity(0.85) }
                }
                Spacer(minLength: 8)
                Image(systemName: item.category.symbolName).symbolVariant(.fill).font(.system(size: 46)).opacity(0.95)
            }.padding(.top, 20)
            Spacer(minLength: 18)
            VStack(spacing: 10) {
                if mask {
                    Image(systemName: "eye.slash").font(.system(size: 44)).frame(height: 150)
                } else if let code {
                    Image(uiImage: code).interpolation(.none).resizable().scaledToFit().frame(width: 150, height: 150)
                }
                HomeCode(item: item).font(.system(.title2, design: .rounded, weight: .bold))
            }
            .foregroundStyle(.black).frame(maxWidth: .infinity).padding(.vertical, 16)
            .background(.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .foregroundStyle(.white).padding(20).frame(height: 392)
        .background {
            RoundedRectangle(cornerRadius: 32, style: .continuous).fill(LinearGradient(colors: HomeStyle.pass(item.category), startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.15), radius: 14, y: 8)
        .task(id: item.setupPayload) { code = item.setupPayload.flatMap { QRCodeGenerator.image(for: $0) } }
    }
}
#endif
