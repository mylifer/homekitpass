import SwiftData
import SwiftUI

struct AccessoryDetailView: View {
    @Bindable var accessory: Accessory

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var isEditing = false
    @State private var confirmDelete = false
    @State private var copied = false

    var body: some View {
        List {
            Section {
                VStack(spacing: 16) {
                    if let payload = accessory.setupPayload {
                        QRCodeCard(payload: payload)
                    }
                    codeCard
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } footer: {
                if accessory.setupPayload != nil {
                    Text("Başka bir iPhone'da Ev uygulamasında “Aksesuar Ekle” deyip bu QR kodu tarayabilirsiniz.")
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }
            }

            Section("Bilgiler") {
                LabeledContent("Oda", value: accessory.room.isEmpty ? "—" : accessory.room)
                LabeledContent("Kategori") {
                    Label(accessory.category.displayName, systemImage: accessory.category.symbolName)
                }
                LabeledContent("Standart", value: accessory.ecosystem.displayName)
                if !accessory.manufacturer.isEmpty {
                    LabeledContent("Üretici", value: accessory.manufacturer)
                }
                if !accessory.model.isEmpty {
                    LabeledContent("Model", value: accessory.model)
                }
                if let setupID = accessory.setupID {
                    LabeledContent("Kurulum kimliği", value: setupID)
                }
                if let payload = accessory.setupPayload {
                    LabeledContent("QR içeriği") {
                        Text(payload)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                    }
                }
            }

            if !accessory.notes.isEmpty {
                Section("Notlar") {
                    Text(accessory.notes)
                        .textSelection(.enabled)
                }
            }

            Section {
                LabeledContent("Eklendi", value: accessory.createdAt.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("Güncellendi", value: accessory.updatedAt.formatted(date: .abbreviated, time: .shortened))
            }

            Section {
                Button("Aksesuarı sil", role: .destructive) {
                    confirmDelete = true
                }
            }
        }
        .navigationTitle(accessory.displayName)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    accessory.isFavorite.toggle()
                    accessory.updatedAt = Date()
                } label: {
                    Label("Favori", systemImage: accessory.isFavorite ? "star.fill" : "star")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Düzenle") { isEditing = true }
            }
        }
        .sheet(isPresented: $isEditing) {
            NavigationStack {
                AccessoryFormView(draft: AccessoryDraft(accessory: accessory), editing: accessory)
            }
        }
        .confirmationDialog("\(accessory.displayName) silinsin mi?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                // Önce ekrandan çık; silinmiş bir modeli göstermeye çalışmasın.
                let accessory = accessory
                let context = modelContext
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(400))
                    context.delete(accessory)
                }
            }
        } message: {
            Text("Bu işlem geri alınamaz. Kodu kaybetmemek için önce yedek almanız önerilir.")
        }
    }

    private var codeCard: some View {
        Button {
            UIPasteboard.general.string = accessory.setupCode
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation { copied = true }
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                withAnimation { copied = false }
            }
        } label: {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    CategoryIcon(category: accessory.category, size: 28)
                    Text(accessory.ecosystem == .homeKit ? "HomeKit kurulum kodu" : "Matter eşleştirme kodu")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text(accessory.setupCode)
                    .font(.system(size: 34, weight: .semibold, design: .monospaced))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .foregroundStyle(.primary)
                Label(copied ? "Kopyalandı" : "Kopyalamak için dokunun",
                      systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
                    .font(.caption)
                    .foregroundStyle(copied ? .green : .secondary)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// HomeKit etiketlerine benzeyen, taranabilir QR kod kartı.
struct QRCodeCard: View {
    let payload: String

    var body: some View {
        Group {
            if let image = QRCodeGenerator.image(for: payload) {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .padding(20)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .frame(maxWidth: 260)
                    .accessibilityLabel("Kurulum QR kodu")
            }
        }
        .padding(.top, 8)
    }
}
