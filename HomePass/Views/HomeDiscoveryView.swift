import Network
import SwiftUI

struct HomeDiscoveryView: View {
    let setupID: String
    @Binding var draft: AccessoryDraft
    @AppStorage("lookupHomeKitOnScan") private var enabled = false
    @State private var attempt = 0
    @State private var matches: [HomeAdvertisement] = []
    @State private var searching = false
    @State private var unavailable = false
    @State private var session = UUID()

    var body: some View {
        Section {
            Toggle("HomeKit QR ile yerel ağda ara", isOn: $enabled)
            if enabled {
                if searching {
                    ProgressView("Cihaz duyuruları kontrol ediliyor…")
                } else {
                    if unavailable {
                        Text("Yerel ağa ulaşılamadı. Wi-Fi bağlantısını ve Yerel Ağ iznini kontrol et.")
                    } else if matches.count == 1, let match = matches.first {
                        LabeledContent("Yayınlanan model", value: match.model.isEmpty ? "Belirtilmemiş" : match.model)
                        LabeledContent("Seri numarası", value: match.serial.isEmpty ? "Yayınlanmıyor" : match.serial)
                        if (!draft.model.isEmpty && !match.model.isEmpty && SerialReader.key(draft.model) != SerialReader.key(match.model)) ||
                            (!draft.serialNumber.isEmpty && !match.serial.isEmpty && SerialReader.key(draft.serialNumber) != SerialReader.key(match.serial)) {
                            Text("Kayıttaki bilgiler farklı. Cihaz etiketini kontrol et.")
                        } else if (draft.model.isEmpty && !match.model.isEmpty) || (draft.serialNumber.isEmpty && !match.serial.isEmpty) {
                            Button("Cihazı doğruladım, eksikleri doldur") {
                                if draft.model.isEmpty { draft.model = match.model }
                                if draft.serialNumber.isEmpty { draft.serialNumber = match.serial }
                                draft.completeFromModel()
                            }
                        }
                    } else {
                        Text(matches.isEmpty ? "Eşleşme bulunamadı. Cihaz aynı ağda kurulum kimliğini yayınlamıyor olabilir." : "Birden fazla eşleşme bulundu. Cihazın S/N etiketini tara.")
                    }
                    Button("Yeniden ara") { attempt += 1 }
                }
            }
        } footer: {
            Text("Açıldığında HomeKit kurulum kimliği bu iPhone’da ağ duyurularıyla karşılaştırılır. Kod ağa gönderilmez. Seri numarası her cihazda yayınlanmaz.")
        }
        .task(id: "\(setupID)-\(enabled)-\(attempt)") { await discover() }
    }

    @MainActor private func discover() async {
        let token = UUID()
        session = token
        matches = []
        unavailable = false
        searching = enabled
        guard enabled else { return }
        let browser = NWBrowser(for: .bonjourWithTXTRecord(type: "_hap._tcp", domain: "local."), using: .tcp)
        defer {
            browser.cancel()
            if session == token { session = UUID(); searching = false }
        }
        browser.stateUpdateHandler = { state in
            Task { @MainActor in
                guard session == token else { return }
                switch state {
                case .failed, .waiting: unavailable = true
                case .ready: unavailable = false
                default: break
                }
            }
        }
        browser.browseResultsChangedHandler = { results, _ in
            let found = results.compactMap { result -> HomeAdvertisement? in
                guard case .bonjour(let txt) = result.metadata else { return nil }
                var fields: [String:String] = [:]
                for (key, value) in txt.dictionary {
                    guard fields.updateValue(value, forKey: key.lowercased()) == nil else { return nil }
                }
                return HomeAdvertisement(setupID: setupID, fields: fields)
            }
            Task { @MainActor in
                if session == token { matches = found }
            }
        }
        browser.start(queue: .main)
        try? await Task.sleep(for: .seconds(6))
    }
}
