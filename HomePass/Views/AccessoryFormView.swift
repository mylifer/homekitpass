import SwiftData
import SwiftUI

struct AccessoryFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var allAccessories: [Accessory]

    @State private var draft: AccessoryDraft
    private let editing: Accessory?

    init(draft: AccessoryDraft, editing: Accessory?) {
        _draft = State(initialValue: draft)
        self.editing = editing
    }

    private var existingRooms: [String] {
        Array(Set(allAccessories.map(\.room).filter { !$0.isEmpty }))
            .sorted { $0.localizedCompare($1) == .orderedAscending }
    }

    private var codePlaceholder: String {
        draft.ecosystem == .homeKit ? "123-45-678" : "1234-567-8901"
    }

    var body: some View {
        Form {
            Section {
                TextField("Ad (ör. Salon lambası)", text: $draft.name)
                    .textInputAutocapitalization(.sentences)
                HStack {
                    TextField("Oda", text: $draft.room)
                    if !existingRooms.isEmpty {
                        Menu {
                            ForEach(existingRooms, id: \.self) { room in
                                Button(room) { draft.room = room }
                            }
                        } label: {
                            Image(systemName: "chevron.up.chevron.down")
                        }
                    }
                }
                Picker("Kategori", selection: $draft.category) {
                    ForEach(AccessoryCategory.sortedForPicker) { category in
                        Label(category.displayName, systemImage: category.symbolName)
                            .tag(category)
                    }
                }
            }

            Section {
                Picker("Standart", selection: $draft.ecosystem) {
                    ForEach(Ecosystem.allCases) { ecosystem in
                        Text(ecosystem.displayName).tag(ecosystem)
                    }
                }
                .pickerStyle(.segmented)

                TextField(codePlaceholder, text: $draft.setupCode)
                    .keyboardType(.numberPad)
                    .font(.title3.monospacedDigit())
                    .onChange(of: draft.setupCode) { _, newValue in
                        let formatted = SetupCodeFormatter.format(newValue, for: draft.ecosystem)
                        if formatted != newValue { draft.setupCode = formatted }
                    }

                if draft.ecosystem == .homeKit {
                    TextField("Kurulum kimliği (isteğe bağlı, ör. 7XJF)", text: $draft.setupID)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .onChange(of: draft.setupID) { _, newValue in
                            let cleaned = String(newValue.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(4))
                            if cleaned != newValue { draft.setupID = cleaned }
                        }
                }

                if draft.resolvedPayload != nil {
                    Label("QR kod gösterilebilir", systemImage: "qrcode")
                        .foregroundStyle(.green)
                        .font(.footnote)
                }
            } header: {
                Text("Kurulum kodu")
            } footer: {
                codeFooter
            }
            .onChange(of: draft.ecosystem) { _, newValue in
                draft.setupCode = SetupCodeFormatter.format(draft.setupCode, for: newValue)
            }

            Section("Cihaz") {
                TextField("Üretici", text: $draft.manufacturer)
                TextField("Model", text: $draft.model)
                Toggle("Favori", isOn: $draft.isFavorite)
            }

            Section("Notlar") {
                TextField("Seri no, satın alma tarihi, Wi‑Fi bilgisi…", text: $draft.notes, axis: .vertical)
                    .lineLimit(3...8)
            }
        }
        .navigationTitle(editing == nil ? "Yeni aksesuar" : "Düzenle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Vazgeç") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Kaydet", action: save)
                    .disabled(!draft.canSave)
            }
        }
    }

    @ViewBuilder
    private var codeFooter: some View {
        let digits = SetupCodeFormatter.digits(draft.setupCode)
        if !digits.isEmpty && !draft.isCodeValid {
            Label(
                draft.ecosystem == .homeKit
                    ? "HomeKit kodu 8 haneli olmalı (ör. 123-45-678)."
                    : "Matter kodu 11 veya 21 haneli olmalı ve kontrol hanesi doğru olmalı.",
                systemImage: "exclamationmark.triangle"
            )
            .foregroundStyle(.orange)
        } else if draft.ecosystem == .homeKit {
            Text("Kurulum kimliği, QR kodu taradığınızda otomatik dolar. Elle eklenen kodlarda QR üretmek için gereklidir; genellikle etiketteki QR kodun altında yazar.")
        }
    }

    private func save() {
        if let editing {
            draft.apply(to: editing)
        } else {
            let accessory = Accessory(name: draft.trimmedName, setupCode: draft.setupCode)
            draft.apply(to: accessory)
            modelContext.insert(accessory)
        }
        try? modelContext.save()
        dismiss()
    }
}
