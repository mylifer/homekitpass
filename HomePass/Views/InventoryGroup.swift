import SwiftData
import SwiftUI

// The devices behind one home screen group, each as a card that leads with its code.
struct InventoryGroup: View {
    let title: String
    var editSerial = false
    let includes: (Accessory) -> Bool
    @State private var serialItem: Accessory?
    @State private var codeItem: Accessory?
    @State private var selectedID: UUID?
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }, sort: \Accessory.name) private var items: [Accessory]

    var body: some View {
        let results = items.filter(includes)
        ScrollView {
            LazyVStack(spacing: 14) {
                ForEach(results) { item in
                    DeviceCard(item: item, place: item.roomTitle == title ? "" : item.room, editSerial: editSerial) {
                        if editSerial { serialItem = item } else { selectedID = item.uuid }
                    } showCode: { codeItem = item }
                }
                if !results.isEmpty {
                    Text("\(results.count) cihaz").font(.footnote).foregroundStyle(.secondary).padding(.top, 6)
                }
            }
            .frame(maxWidth: 600)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle(title)
        .sheet(item: $serialItem) { SerialEditor(item: $0) }
        .sheet(item: $codeItem) { SetupCodeSheet(accessory: $0) }
        // Saving the missing value removes the source card. Keep the destination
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

private struct DeviceCard: View {
    let item: Accessory
    let place: String
    let editSerial: Bool
    let open: () -> Void
    let showCode: () -> Void
    @AppStorage("maskPIN") private var mask = false

    var body: some View {
        VStack(spacing: 14) {
            Button(action: open) {
                HStack(spacing: 12) {
                    ProductImage(item: item, size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.displayName).font(.headline).lineLimit(2).multilineTextAlignment(.leading)
                        let info = [item.brand, place].filter { !$0.isEmpty }.joined(separator: " · ")
                        if !info.isEmpty { Text(info).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                    }
                    Spacer(minLength: 0)
                    if item.isFavorite { Image(systemName: "star.fill").font(.footnote).foregroundStyle(.yellow) }
                    Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            panel
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    @ViewBuilder private var panel: some View {
        if editSerial || item.setupCode.isEmpty {
            Button(action: open) {
                Label(editSerial ? "Seri numarası ekle" : "Kod ekle", systemImage: editSerial ? "barcode.viewfinder" : "qrcode.viewfinder")
                    .font(.body.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(editSerial ? Color.accentColor : .orange)
                    .background((editSerial ? Color.accentColor : .orange).opacity(0.13), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }.buttonStyle(.plain)
        } else {
            HStack(spacing: 4) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(item.ecosystem.displayName) kodu").font(.caption).foregroundStyle(.secondary)
                    Text(mask ? String(item.setupCode.map { $0.isNumber ? "•" : $0 }) : item.setupCode)
                        .font(.system(.title2, design: .rounded, weight: .bold)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .accessibilityLabel(mask ? "Kod gizli" : item.setupCode)
                }
                Spacer(minLength: 0)
                if item.setupPayload != nil {
                    Button(action: showCode) {
                        Image(systemName: "qrcode").frame(width: 44, height: 44).contentShape(Rectangle())
                    }.buttonStyle(.borderless).tint(.accentColor).accessibilityLabel("\(item.displayName) QR kodu")
                }
                CopyCodeButton(accessory: item)
            }
            .font(.title3)
            .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 10)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}
