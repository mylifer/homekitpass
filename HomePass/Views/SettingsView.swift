import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Accessory.name) private var accessories: [Accessory]

    @State private var exportDocument: BackupDocument?
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var message: (title: String, body: String)?

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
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
                    Button {
                        export()
                    } label: {
                        Label("Yedeği dışa aktar", systemImage: "square.and.arrow.up")
                    }
                    .disabled(accessories.isEmpty)

                    Button {
                        showImporter = true
                    } label: {
                        Label("Yedekten geri yükle", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Yedekleme")
                } footer: {
                    Text("Yedek, kodları ve ekli fotoğrafları şifrelenmemiş JSON biçiminde içerir. Güvenli bir yerde saklayın. Dosyalar uygulamasında iCloud Drive ya da Google Drive'ı seçerek kaydedebilirsiniz. Geri yüklemede mevcut kayıtlar silinmez; aynı kayıt varsa daha yeni olan korunur.")
                }

                Section("Hakkında") {
                    LabeledContent("Kayıtlı aksesuar", value: "\(accessories.count)")
                    LabeledContent("Sürüm", value: appVersion)
                }
            }
            .navigationTitle("Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                }
            }
            .fileExporter(
                isPresented: $showExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: BackupService.defaultFileName
            ) { result in
                switch result {
                case .success:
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

    private func export() {
        do {
            exportDocument = BackupDocument(data: try BackupService.exportData(accessories))
            showExporter = true
        } catch {
            message = ("Yedek oluşturulamadı", error.localizedDescription)
        }
    }

    private func handleImport(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            let summary = try BackupService.importData(data, into: modelContext)
            var lines = ["\(summary.inserted) yeni aksesuar eklendi."]
            if summary.updated > 0 { lines.append("\(summary.updated) kayıt güncellendi.") }
            if summary.skipped > 0 { lines.append("\(summary.skipped) kayıt zaten güncel.") }
            message = ("Geri yükleme tamamlandı", lines.joined(separator: "\n"))
        } catch {
            message = ("Geri yükleme başarısız", "Dosya okunamadı: \(error.localizedDescription)")
        }
    }
}
