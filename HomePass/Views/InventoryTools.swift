import SwiftData
import SwiftUI
import UserNotifications
import UniformTypeIdentifiers

struct ReminderPlan: Equatable {
    struct Entry: Equatable {
        let id: String
        let date: Date
        let title: String
        let body: String
        let device: UUID
    }
    var entries: [Entry] = []
    init(items: [Accessory], enabled: Bool) {
        guard enabled else { return }
        let calendar = Calendar.current
        for item in items where item.archivedAt == nil {
            for (date, days, body) in [(item.warrantyEnd,30,"Garantisi 30 gün sonra bitiyor."),
                                       (item.warrantyEnd,7,"Garantisi 7 gün sonra bitiyor."),
                                       (item.maintenanceDate,0,"Bugün bakım günü.")] {
                guard let date, let day = calendar.date(byAdding: .day, value: -days, to: date),
                      let fire = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: day),
                      fire > .now else { continue }
                entries.append(Entry(id: "inventory-\(item.uuid)-\(days)", date: fire,
                                     title: item.displayName, body: body, device: item.uuid))
            }
        }
        entries.sort { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
    }

    func schedule() async {
        let center = UNUserNotificationCenter.current()
        let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("inventory-") }
        guard !Task.isCancelled else { return }
        center.removePendingNotificationRequests(withIdentifiers: old)
        for entry in entries.prefix(60) {
            guard !Task.isCancelled else { return }
            let content = UNMutableNotificationContent()
            content.title = entry.title
            content.body = entry.body
            content.userInfo = [ReminderTap.key: entry.device.uuidString]
            content.sound = .default
            let components = Calendar.current.dateComponents([.year,.month,.day,.hour,.minute], from: entry.date)
            try? await center.add(UNNotificationRequest(identifier: entry.id, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)))
        }
    }
}

// The device whose reminder was tapped, until the home screen has opened it.
@MainActor @Observable final class ReminderTap {
    static let shared = ReminderTap()
    nonisolated static let key = "device"
    var device: UUID?
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    // Handler variants on purpose: the async ones finish off the main thread, which UIKit rejects.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler done: @escaping () -> Void) {
        ReminderTap.shared.device = (response.notification.request.content.userInfo[ReminderTap.key] as? String)
            .flatMap { UUID(uuidString: $0) }
        done()
    }
}

struct InventorySettings: View {
    let items: [Accessory]
    @AppStorage("remind") private var remind = false
    @AppStorage("showFavs") private var favorites = true
    @AppStorage("showRecent") private var recent = true
    @AppStorage("maskPIN") private var mask = false
    @AppStorage("hideRecording") private var hideRecording = true
    @State private var denied = false
    var body: some View {
        Section("Görünüm") {
            Toggle("Favorileri ana sayfada göster", isOn: $favorites)
            Toggle("Son güncellenenleri göster", isOn: $recent)
            Toggle("Ekran kaydında uygulamayı gizle", isOn: $hideRecording)
            Toggle("Kodları gizle", isOn: $mask)
        }
        Section {
            Toggle("Garanti ve bakım bildirimleri", isOn: Binding(get: { remind }, set: { enabled in
                if !enabled { remind = false; return }
                Task {
                    let result = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                    remind = result == true
                    denied = !remind
                }
            }))
            NavigationLink("Son Silinenler") { Trash() }
            NavigationLink("Envanter ve PDF") { InventoryReport(items: items) }
        } footer: {
            Text("Garanti bitiminden 30 ve 7 gün önce, bakım günü saat 10.00’da bildirim al. Bildirime dokununca cihaz açılır. En yakın 60 hatırlatma planlanır.")
        }.alert("Bildirim izni gerekiyor", isPresented: $denied) {
            Button("Ayarları aç") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
            Button("Vazgeç", role: .cancel) {}
        }
    }
}

private struct Trash: View {
    @Query(filter: #Predicate<Accessory> { $0.archivedAt != nil }, sort: \Accessory.archivedAt, order: .reverse)
    private var items: [Accessory]
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }) private var active: [Accessory]
    @Environment(\.modelContext) private var context
    @State private var pending: Accessory?
    @State private var conflict = false
    var body: some View {
        List {
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.displayName).font(.headline)
                    if let date = item.deletionDate { Text("Silineceği tarih · " + date.formatted(date: .abbreviated, time: .omitted)).font(.caption) }
                    HStack {
                        Button("Geri yükle") {
                            if let id = item.homeAccessoryID, active.contains(where: { $0.homeAccessoryID == id }) {
                                conflict = true
                            } else { item.archivedAt = nil; item.updatedAt = .now }
                        }
                        Spacer()
                        Button("Kalıcı sil", role: .destructive) { pending = item }
                    }.buttonStyle(.borderless)
                }
            }
        }.navigationTitle("Son Silinenler")
        .overlay { if items.isEmpty { ContentUnavailableView("Silinen cihaz yok", systemImage: "trash") } }
        .confirmationDialog("Bu cihaz kalıcı olarak silinsin mi?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible, presenting: pending) { item in
            Button("Kalıcı sil", role: .destructive) { context.delete(item) }
        }
        .alert("Apple Ev bağlantısı başka bir kayıtta. Önce o bağlantıyı kaldır.", isPresented: $conflict) { Button("Tamam") {} }
    }
}

struct MovingList: View {
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }, sort: \Accessory.room) private var items: [Accessory]
    var body: some View {
        List {
            let ready = items.filter { $0.moveStage == "Kuruldu" }.count
            ProgressView("\(ready) / \(items.count) kuruldu", value: Double(ready), total: Double(max(1, items.count)))
            ForEach(items) { item in
                Picker(selection: Binding(get: { item.moveStage ?? Inventory.moving[0] }, set: { item.moveStage = $0; item.updatedAt = .now })) {
                    ForEach(Inventory.moving, id: \.self) { Text($0) }
                } label: {
                    VStack(alignment: .leading) {
                        Text(item.displayName)
                        Text(item.roomTitle).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }.navigationTitle("Taşınma")
    }
}

struct InventoryReport: View {
    let items: [Accessory]
    @State private var byRoom = true
    @State private var document: ReportDocument?
    @State private var export = false
    @State private var failed = false
    private var groups: [String: [Accessory]] {
        Dictionary(grouping: items) { byRoom ? $0.roomTitle : ($0.manufacturer.isEmpty ? "Üretici belirtilmedi" : $0.manufacturer) }
    }
    var body: some View {
        let grouped = groups
        List {
            Section {
                totals(items)
                Text("\(items.filter { $0.price != nil }.count) / \(items.count) cihazın fiyatı girildi.").font(.footnote)
                Button("PDF kaydet", systemImage: "doc.richtext") {
                    document = ReportDocument(data: InventoryPDF.report(items))
                    export = true
                }.disabled(items.isEmpty)
            } header: { Text("Toplam harcama") }
              footer: { Text("PDF cihaz adlarını, odaları, üreticileri, modelleri, fiyatları ve garanti tarihlerini içerir. Kurulum kodları, seri numaraları ve ekler hariçtir.") }
            Picker("Grupla", selection: $byRoom) { Text("Oda").tag(true); Text("Üretici").tag(false) }.pickerStyle(.segmented)
            ForEach(grouped.keys.sorted(), id: \.self) { key in
                let devices = grouped[key] ?? []
                Section(key) {
                    LabeledContent("Cihaz", value: "\(devices.count)")
                    totals(devices)
                }
            }
        }.navigationTitle("Envanter")
        .fileExporter(isPresented: $export, document: document, contentType: .pdf, defaultFilename: "HomePass-Envanter") { result in
            if case .failure = result { failed = true }
            document = nil
        }
        .alert("Dosya kaydedilemedi", isPresented: $failed) { Button("Tamam") {} }
    }

    private func totals(_ devices: [Accessory]) -> some View {
        let amounts = Inventory.totals(devices)
        return ForEach(amounts.keys.sorted(), id: \.self) { code in
            LabeledContent(code, value: (amounts[code] ?? 0).formatted(.currency(code: code)))
        }
    }
}

struct ReportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

enum InventoryPDF {
    static func report(_ items: [Accessory]) -> Data {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        return UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            func line(_ text: String, _ y: CGFloat, _ size: CGFloat, bold: Bool = false) {
                let style = NSMutableParagraphStyle()
                style.lineBreakMode = .byTruncatingTail
                (text.replacingOccurrences(of: "\n", with: " ") as NSString).draw(in: CGRect(x: 36,y: y,width: 523,height: size + 8),
                    withAttributes: [.font: bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size),
                                     .foregroundColor: UIColor.black, .paragraphStyle: style])
            }
            for (index,item) in items.sorted(by: { $0.roomTitle < $1.roomTitle }).enumerated() {
                if index % 10 == 0 {
                    context.beginPage()
                    line("HomePass  /  Envanter", 32, 21, bold: true)
                    line(Date.now.formatted(date: .abbreviated,time: .omitted) + "    ·    \(index / 10 + 1)", 64, 11)
                }
                let y = CGFloat(100 + (index % 10) * 71)
                line(item.displayName + "    /    " + item.roomTitle, y, 14, bold: true)
                line([item.manufacturer, item.model, item.lifeStage ?? Inventory.stages[0]].filter { !$0.isEmpty }.joined(separator: " · "), y+20, 12)
                let price = item.price?.formatted(.currency(code: item.currency ?? "TRY")) ?? "—"
                line("Fiyat  \(price)    ·    Garanti  " + (item.warrantyEnd?.formatted(date: .abbreviated, time: .omitted) ?? "—"), y+38, 11)
            }
        }
    }
}
