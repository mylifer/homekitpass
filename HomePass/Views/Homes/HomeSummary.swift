#if PREVIEW_INVENTORY && targetEnvironment(simulator)
import Charts
import SwiftUI

// 3. Rings and highlights, after Fitness and Health.
struct HomeSummary: View {
    let items: [Accessory]
    let scan: () -> Void
    @AppStorage("lastBackup") private var lastBackup = 0.0

    private struct Ring: Identifiable {
        let id: String
        let done: Int
        let color: Color
    }

    private struct Spend: Identifiable {
        let id: String
        let total: Double
    }

    private var rings: [Ring] {
        [Ring(id: "Kurulum kodu", done: items.filter { !$0.setupCode.isEmpty }.count, color: Color(red: 0, green: 0.72, blue: 0.68)),
         Ring(id: "Seri numarası", done: items.filter { !$0.effectiveSerial.isEmpty }.count, color: .orange),
         Ring(id: "Garanti tarihi", done: items.filter { $0.warrantyEnd != nil }.count, color: .indigo)]
    }

    private var spending: [Spend] {
        HomeStyle.rooms(items).map { room in
            let total = items.filter { $0.roomTitle == room && ($0.currency ?? "TRY") == "TRY" }.compactMap(\.price).reduce(0, +)
            return Spend(id: room, total: HomeStyle.amount(total))
        }.filter { $0.total > 0 }.sorted { $0.total > $1.total }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                overview.padding(.top, 8)
                favorites
                HStack(spacing: 14) { warranty; backup }.fixedSize(horizontal: false, vertical: true)
                if !spending.isEmpty { chart }
            }.padding(.horizontal, 16).padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Özet")
    }

    private var overview: some View {
        let missing = items.filter { $0.setupCode.isEmpty }
        return VStack(spacing: 18) {
            HStack(spacing: 22) {
                ZStack {
                    ForEach(Array(rings.enumerated()), id: \.element.id) { index, ring in
                        let share = Double(ring.done) / Double(max(1, items.count))
                        ZStack {
                            Circle().stroke(ring.color.opacity(0.18), lineWidth: 15)
                            Circle().trim(from: 0, to: share)
                                .stroke(ring.color.gradient, style: StrokeStyle(lineWidth: 15, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }.padding(CGFloat(index) * 18 + 7.5)
                    }
                }.frame(width: 146, height: 146).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(rings) { ring in
                        VStack(alignment: .leading, spacing: 0) {
                            Text(ring.id).font(.subheadline.weight(.medium))
                            HStack(alignment: .firstTextBaseline, spacing: 2) {
                                Text("\(ring.done)").font(.system(.title2, design: .rounded, weight: .bold)).foregroundStyle(ring.color)
                                Text("/\(items.count)").font(.system(.subheadline, design: .rounded, weight: .semibold)).foregroundStyle(.secondary)
                            }
                        }.accessibilityElement(children: .combine)
                    }
                }
                Spacer(minLength: 0)
            }
            if !missing.isEmpty {
                Button(action: scan) {
                    Label("\(missing.count) eksik kodu tara", systemImage: "qrcode.viewfinder")
                        .font(.headline).foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(HomeStyle.brand, in: Capsule())
                }.buttonStyle(.plain)
            }
        }.homeCard()
    }

    private var favorites: some View {
        let rows = Array(items.filter { $0.isFavorite && !$0.setupCode.isEmpty }.prefix(3))
        return VStack(alignment: .leading, spacing: 6) {
            title("Favoriler", "star.fill", .yellow, shelf: .favorites)
            ForEach(rows) { item in
                HStack(spacing: 12) {
                    NavigationLink(value: item) {
                        HStack(spacing: 12) {
                            DeviceTile(item: item, size: 40)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.displayName).font(.body.weight(.medium)).lineLimit(1)
                                HomeCode(item: item).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    CopyButton(item: item)
                }.padding(.vertical, 5)
                if item.id != rows.last?.id { Divider().padding(.leading, 52) }
            }
        }.homeCard()
    }

    private var warranty: some View {
        let next = items.filter(\.warrantySoon).min { ($0.warrantyEnd ?? .distantFuture) < ($1.warrantyEnd ?? .distantFuture) }
        return tile("Garanti", "checkmark.shield.fill", .green,
                    value: next.flatMap { $0.daysUntil($0.warrantyEnd) }.map { "\($0)" } ?? "Tamam", unit: next == nil ? "" : "gün",
                    note: next?.displayName ?? "Yakında biten yok")
    }

    private var backup: some View {
        let days = lastBackup == 0 ? nil : Calendar.current.dateComponents([.day], from: Date(timeIntervalSince1970: lastBackup), to: .now).day
        return tile("Yedek", "externaldrive.fill", .blue, value: days.map { $0 == 0 ? "Bugün" : "\($0)" } ?? "Yok",
                    unit: (days ?? 0) > 0 ? "gün önce" : "", note: days == nil ? "İlk yedeğini oluştur" : "Parolalı yedek")
    }

    private var chart: some View {
        VStack(alignment: .leading, spacing: 14) {
            title("Harcama", "chart.bar.fill", .indigo, shelf: nil)
            Text(spending.map(\.total).reduce(0, +), format: .currency(code: "TRY").precision(.fractionLength(0)))
                .font(.system(.title, design: .rounded, weight: .bold))
            Chart(spending) { spend in
                BarMark(x: .value("Oda", spend.id), y: .value("Tutar", spend.total), width: .ratio(0.62))
                    .foregroundStyle(Color.indigo.gradient).cornerRadius(7)
            }
            .chartXAxis { AxisMarks { AxisValueLabel() } }
            .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) }
            .frame(height: 150)
        }.homeCard()
    }

    @ViewBuilder private func title(_ text: String, _ symbol: String, _ color: Color, shelf: HomeShelf?) -> some View {
        let content = HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color)
            Text(text)
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
        }.font(.headline).contentShape(Rectangle())
        if let shelf { NavigationLink(value: shelf) { content }.buttonStyle(.plain) }
        else { NavigationLink { InventoryReport(items: items) } label: { content }.buttonStyle(.plain) }
    }

    private func tile(_ name: String, _ symbol: String, _ color: Color, value: String, unit: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label { Text(name) } icon: { Image(systemName: symbol).foregroundStyle(color) }.font(.headline)
            Spacer(minLength: 14)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.system(.title, design: .rounded, weight: .bold))
                Text(unit).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            }.lineLimit(1).minimumScaleFactor(0.7)
            Text(note).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).homeCard()
    }
}
#endif
