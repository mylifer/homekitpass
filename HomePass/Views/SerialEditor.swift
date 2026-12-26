import SwiftData
import SwiftUI

/// No automatic HomeKit or network lookup while viewing or editing a serial.
struct SerialEditor: View {
    let item: Accessory
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }) private var devices: [Accessory]
    @State private var serial = ""
    @State private var scanning = false
    @State private var error: String?

    private var value: String { serial.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var valid: Bool {
        (1...64).contains(value.count) && value.rangeOfCharacter(from: .controlCharacters) == nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Cihaz", value: item.displayName)
                    LabeledContent("Oda", value: item.roomTitle)
                    if !item.model.isEmpty { LabeledContent("Model", value: item.model) }
                }
                Section {
                    TextField("Seri numarası", text: $serial)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Button("Tara veya ekran görüntüsü seç", systemImage: "barcode.viewfinder") { scanning = true }
                }
                footer: {
                    Text("Cihazın S/N etiketini kullan. Yalnızca seri numarası değişir.")
                }
            }
            .navigationTitle("Seri numarası ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Kaydet", action: save).disabled(!valid) }
            }
            .sheet(isPresented: $scanning) {
                NavigationStack {
                    ScannerView(attachment: item.attachment) { result in
                        serial = result
                        scanning = false
                    }
                    .navigationTitle("Seri numarasını tara")
                    .toolbar { Button("Vazgeç") { scanning = false } }
                }
            }
            .alert("Kaydedilemedi", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("Tamam") {}
            } message: { Text(error ?? "") }
        }.onAppear { HomeTrace.record(.serialEditor) }
    }

    private func save() {
        guard valid, item.archivedAt == nil, item.effectiveSerial.isEmpty else {
            error = "Kayıt değişti. Cihazı yeniden aç."
            return
        }
        if devices.contains(where: { $0.uuid != item.uuid && SerialReader.key($0.effectiveSerial) == SerialReader.key(value) }) {
            error = "Bu seri numarası başka bir cihazda kayıtlı. Etiketi kontrol et."
            return
        }
        do {
            try context.transaction {
                item.serialNumber = value
                item.updatedAt = .now
            }
            HomeTrace.record(.serialSaved)
            dismiss()
        } catch { self.error = "Seri numarası kaydedilemedi." }
    }
}
