import Security
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Only the user-selected directory bookmark and export timestamps go to preferences.
private enum BackupFolder {
    static var key: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.mylifer.homekitpass.autobackup",
         kSecAttrAccount as String: "local"]
    }

    // Without a password nothing is kept in the keychain and files are written as they are.
    static func configure(_ url: URL, password: String?) throws -> Data {
        guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
        defer { url.stopAccessingSecurityScopedResource() }
        let data = try url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
        guard let password else { return data }
        var values = [kSecValueData as String: Data(password.utf8)] as [String: Any]
        values[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let result = SecItemUpdate(key as CFDictionary, values as CFDictionary)
        if result == errSecItemNotFound {
            guard SecItemAdd(key.merging(values) { _, new in new } as CFDictionary, nil) == errSecSuccess else {
                throw ProtectedBackup.Failure.key
            }
        } else if result != errSecSuccess { throw ProtectedBackup.Failure.key }
        return data
    }

    static func write(_ json: Data, bookmark: Data, plain: Bool) throws {
        let contents = plain ? json : try seal(json)
        var stale = false
        let url = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
        guard !stale, url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileWriteNoPermission) }
        defer { url.stopAccessingSecurityScopedResource() }
        let file = url.appendingPathComponent(BackupService.defaultFileName + "-" + String(UUID().uuidString.prefix(8)) + ".json")
        var failure: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: file, options: [], error: &failure) { target in
            do { try contents.write(to: target, options: .withoutOverwriting) } catch { writeError = error }
        }
        if let failure { throw failure }
        if let writeError { throw writeError }
    }

    private static func seal(_ json: Data) throws -> Data {
        var query = key
        query[kSecReturnData as String] = true
        var value: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &value) == errSecSuccess,
              let data = value as? Data, let password = String(data: data, encoding: .utf8) else { throw ProtectedBackup.Failure.key }
        return try ProtectedBackup.seal(json, password: password)
    }
}

struct AutomaticBackup: ViewModifier {
    @Environment(\.scenePhase) private var phase
    @AppStorage("backupFolder") private var bookmark = Data()
    @AppStorage("backupPlain") private var plain = false
    @AppStorage("autoDate") private var last = 0.0
    @AppStorage("autoFailed") private var failed = false
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }) private var items: [Accessory]
    @State private var running = false

    func body(content: Content) -> some View {
        content.task(id: phase == .active && !bookmark.isEmpty ? items.map(\.updatedAt).max() : nil) {
            guard phase == .active, !bookmark.isEmpty, !items.isEmpty, !running,
                  !Calendar.current.isDateInToday(Date(timeIntervalSince1970: last)),
                  items.contains(where: { $0.updatedAt.timeIntervalSince1970 > last }) else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            let destination = bookmark
            let plain = plain
            let snapshot = Date()
            running = true
            defer { running = false }
            do {
                HomeTrace.record(.backup)
                let json = try BackupService.exportData(items)
                try await Task.detached(priority: .utility) { try BackupFolder.write(json, bookmark: destination, plain: plain) }.value
                HomeTrace.record(.backedUp)
                if destination == bookmark { last = snapshot.timeIntervalSince1970; failed = false }
            } catch {
                HomeTrace.record(.backupFailed)
                if destination == bookmark { failed = true }
            }
        }
    }
}

struct BackupOptions: View {
    @AppStorage("backupFolder") private var bookmark = Data()
    @AppStorage("backupPlain") private var plain = false
    @AppStorage("autoDate") private var last = 0.0
    @AppStorage("autoFailed") private var failed = false
    @State private var password = ""
    @State private var repeatPassword = ""
    @State private var protect = false
    @State private var selecting = false
    @State private var error = false

    var body: some View {
        Form {
            Section {
                if bookmark.isEmpty {
                    Toggle("Parola ile koru", isOn: $protect)
                    if protect {
                        SecureField("En az 10 karakter", text: $password)
                        SecureField("Parola tekrarı", text: $repeatPassword)
                    }
                    Button("Klasör seç ve etkinleştir") { selecting = true }
                        .disabled(protect && (password.count < 10 || password != repeatPassword))
                } else {
                    Label(plain ? "Otomatik yedekleme açık" : "Parolalı otomatik yedekleme açık", systemImage: plain ? "checkmark.circle" : "lock.doc")
                    if last > 0 { Text(Date(timeIntervalSince1970: last), style: .date) }
                    if failed { Text("Yazılamadı. Klasör erişimini kontrol edip yeniden etkinleştir.").foregroundStyle(.orange) }
                    Button(plain ? "Kapat" : "Kapat ve kayıtlı parolayı kaldır", role: .destructive) {
                        let status = SecItemDelete(BackupFolder.key as CFDictionary)
                        guard status == errSecSuccess || status == errSecItemNotFound else { error = true; return }
                        bookmark = Data()
                        plain = false
                        last = 0
                        failed = false
                    }
                }
            } footer: {
                Text("Değişiklik varsa uygulama açıkken günde bir kez seçtiğin klasöre yedek yazılır. iCloud Drive da seçebilirsin. Her yedek ayrı dosyadır. Eski dosyaları kendin yönetirsin.\n\n"
                    + (protect || (!bookmark.isEmpty && !plain)
                       ? "Parola bu cihazın Anahtar Zinciri’nde tutulur. Başka cihazda geri yüklemek için parolayı sakla. Unutulan parola kurtarılamaz."
                       : "Parolasız yedekte kodlar açık durur. Klasöre erişebilen herkes okuyabilir."))
            }
        }
        .navigationTitle("Otomatik yedek")
        .fileImporter(isPresented: $selecting, allowedContentTypes: [.folder]) { result in
            do {
                let folder = try BackupFolder.configure(result.get(), password: protect ? password : nil)
                // First, because a new folder starts the backup.
                plain = !protect
                bookmark = folder
                password = ""
                repeatPassword = ""
            } catch { self.error = true }
        }
        .alert("Yedek ayarı kaydedilemedi", isPresented: $error) { Button("Tamam") {} }
    }
}
