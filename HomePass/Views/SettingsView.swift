import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    var embedded = false
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }, sort: \Accessory.name) private var accessories: [Accessory]

    @State private var exportDocument: BackupDocument?
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var message: (title: String, body: String)?

    @AppStorage("autoDate") private var autoDate = 0.0
    @AppStorage("lastBackup") private var lastBackup: Double = 0
    @State private var pending: Data?
    @State private var password = ""
    @State private var confirmation = ""
    @State private var passwordPrompt = false
    @State private var submitted = false
    @State private var busy = false
    @State private var confirmPlain = false
    @AppStorage(HomeTrace.key) private var history = ""
    @State private var exportedAt = Date()

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                LockSetting()
                InventorySettings(items: accessories)
                Section {
                    if Persistence.isCloudSyncEnabled {
                        let signedIn = FileManager.default.ubiquityIdentityToken != nil
                        Label(signedIn ? "iCloud senkronizasyonu açık" : "iCloud'a giriş yapılmamış",
                              systemImage: signedIn ? "icloud" : "icloud.slash")
                    } else {
                        Label("Veriler bu cihazda saklanıyor", systemImage: "iphone")
                    }
                } header: {
                    Text("Depolama")
                } footer: {
                    Text(Persistence.isCloudSyncEnabled
                         ? "Kodlarınız iCloud özel veritabanınızda saklanır ve aynı Apple hesabındaki cihazlarınızla otomatik eşitlenir."
                         : "Kodlarınızı kaybetmemek için düzenli olarak yedek alın. Yedeği iCloud Drive veya Google Drive klasörüne kaydedebilirsiniz.")
                }

                Section {
                    if max(lastBackup, autoDate) > 0 {
                        let date = Date(timeIntervalSince1970: max(lastBackup, autoDate))
                        LabeledContent("Son dışa aktarım", value: date.formatted(date: .abbreviated, time: .shortened))
                        if accessories.contains(where: { $0.updatedAt > date }) {
                            Label("Yedeklenmemiş değişiklikler var", systemImage: "clock").foregroundStyle(.orange)
                        }
                    }
                    NavigationLink("Otomatik parolalı yedek") { BackupOptions() }
                    Button("Parolalı yedek oluştur", systemImage: "lock.doc") {
                        pending = nil
                        passwordPrompt = true
                    }.disabled(accessories.isEmpty)
                    Button("Yedekten geri yükle", systemImage: "square.and.arrow.down") { showImporter = true }
                    Button("Şifresiz JSON aktar", systemImage: "doc") { confirmPlain = true }
                        .disabled(accessories.isEmpty)
                } header: {
                    Text("Yedekleme")
                } footer: {
                    Text("Parolalı yedek aktif kayıtları, kodları ve fotoğrafları birlikte korur. Son silinenler yedeğe dahil edilmez. Parolanı unutursan kurtarılamaz. Geri yüklerken aynı kaydın daha yeni sürümü korunur.")
                }

                if !history.isEmpty {
                    Section("Son işlemler") {
                        Text(history).font(.caption.monospacedDigit()).textSelection(.enabled)
                        Button("Geçmişi temizle") { history = "" }
                    }
                }

                Section("Hakkında") {
                    LabeledContent("Kayıtlı aksesuar", value: "\(accessories.count)")
                    LabeledContent("Sürüm", value: appVersion)
                }
            }
            .disabled(busy)
            .overlay { if busy { ProgressView().padding().background(.regularMaterial, in: Capsule()) } }
            .interactiveDismissDisabled(busy)
            .confirmationDialog("Şifresiz yedek oluşturulsun mu?", isPresented: $confirmPlain, titleVisibility: .visible) {
                Button("Şifresiz aktar", role: .destructive) { export(password: nil) }
            } message: { Text("Dosyaya erişebilen herkes kurulum kodlarını, ev bilgilerini ve fotoğrafları görebilir.") }
            .sheet(isPresented: $passwordPrompt, onDismiss: clearPrompt) {
                NavigationStack {
                    Form {
                        Section {
                            SecureField("Parola", text: $password)
                            if pending == nil { SecureField("Parola tekrarı", text: $confirmation) }
                        } footer: {
                            Text(pending == nil ? "En az 10 karakter kullan. Parolan kaydedilmez ve kurtarılamaz." : "Bu dosyayı oluştururken kullandığın parolayı gir.")
                        }
                    }
                    .navigationTitle(pending == nil ? "Yedek parolası" : "Yedeği aç")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Vazgeç") { passwordPrompt = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Devam") {
                                submitted = true
                                passwordPrompt = false
                            }.disabled(pending == nil ? (password.count < 10 || password != confirmation) : password.isEmpty)
                        }
                    }
                }.presentationDetents([.medium, .large])
            }
            .navigationTitle("Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if !embedded { Button("Bitti") { dismiss() }.disabled(busy) }
                }
            }
            .fileExporter(
                isPresented: $showExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: BackupService.defaultFileName
            ) { result in
                exportDocument = nil
                switch result {
                case .success:
                    lastBackup = exportedAt.timeIntervalSince1970
                    message = ("Yedek kaydedildi", "\(accessories.count) aksesuar dışa aktarıldı.")
                case .failure(let error):
                    message = ("Yedek kaydedilemedi", error.localizedDescription)
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                handleImport(result)
            }
            .alert(message?.title ?? "", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(message?.body ?? "")
            }
        }
    }

    private func clearPrompt() {
        if submitted {
            if let data = pending { restore(data, password: password) }
            else { export(password: password) }
        }
        submitted = false
        password = ""
        confirmation = ""
        pending = nil
    }

    private func export(password: String?) {
        busy = true
        exportedAt = Date()
        Task {
            defer { busy = false }
            do {
                let json = try BackupService.exportData(accessories)
                let data = try await Task.detached {
                    if let password { return try ProtectedBackup.seal(json, password: password) }
                    return json
                }.value
                exportDocument = BackupDocument(data: data)
                showExporter = true
            } catch { message = ("Yedek oluşturulamadı", error.localizedDescription) }
        }
    }

    private func handleImport(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            if ProtectedBackup.isProtected(data) {
                pending = data
                passwordPrompt = true
            } else { restore(data, password: nil) }
        } catch { message = ("Dosya okunamadı", error.localizedDescription) }
    }

    private func restore(_ data: Data, password: String?) {
        busy = true
        Task {
            defer { busy = false }
            do {
                let json = try await Task.detached {
                    if let password { return try ProtectedBackup.open(data, password: password) }
                    return data
                }.value
                let summary = try BackupService.importData(json, into: modelContext)
                message = ("Geri yükleme tamamlandı", "\(summary.inserted) yeni · \(summary.updated) güncellendi · \(summary.skipped) atlandı")
            } catch {
                modelContext.rollback()
                message = ("Geri yükleme başarısız", error.localizedDescription)
            }
        }
    }
}
