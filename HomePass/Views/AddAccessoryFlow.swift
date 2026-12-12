import SwiftData
import SwiftUI

struct AddAccessoryFlow: View {
    enum Mode: String, Identifiable {
        case scan
        case manual
        var id: String { rawValue }
    }

    let mode: Mode
    var onSave: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduce
    init(mode: Mode, initial: LabelScan? = nil, onSave: (() -> Void)? = nil) {
        self.mode = mode
        self.onSave = onSave
        _scan = State(initialValue: initial)
    }
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Accessory> { $0.archivedAt == nil }, sort: \Accessory.name) private var accessories: [Accessory]
    @State private var scan: LabelScan?
    @State private var draft: AccessoryDraft?
    @State private var editing: Accessory?
    @State private var search = ""

    var body: some View {
        NavigationStack {
            if let draft {
                AccessoryFormView(draft: draft, editing: editing, onSave: onSave)
                    .transition(reduce ? .identity : .move(edge: .trailing).combined(with: .opacity))
            } else if let scan {
                destination(for: scan)
            } else if mode == .scan {
                ScannerView { result in
                    let incoming = AccessoryDraft(labelScan: result)
                    if accessories.contains(where: { $0.setupCode.isEmpty }) ||
                        incoming.duplicate(in: accessories, excluding: nil) != nil {
                        scan = result
                    } else { draft = incoming }
                } onManualEntry: {
                    draft = AccessoryDraft()
                }
                .navigationTitle("Kod tara")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { cancel }
            } else {
                AccessoryFormView(draft: AccessoryDraft(), editing: nil)
            }
        }.animation(reduce ? nil : .snappy, value: draft != nil)
    }

    private var cancel: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Vazgeç") { dismiss() }
        }
    }

    private func destination(for scan: LabelScan) -> some View {
        let incoming = AccessoryDraft(labelScan: scan)
        let missing = accessories.filter {
            $0.setupCode.isEmpty && (search.isEmpty ||
                [$0.name, $0.room, $0.homeName ?? "", $0.model].contains { $0.localizedStandardContains(search) })
        }.sorted { incoming.matchScore(for: $0) > incoming.matchScore(for: $1) }
        return List {
            if let existing = incoming.duplicate(in: accessories, excluding: nil) {
                Section("Bu kod zaten kayıtlı") {
                    if scan.code.isFullPayload && (existing.setupPayload == nil || existing.setupPayload == incoming.setupPayload) {
                        Button("QR ile eksik bilgileri tamamla", systemImage: "wand.and.stars") {
                            var linked = AccessoryDraft(accessory: existing)
                            linked.attachLabel(scan)
                            editing = existing
                            draft = linked
                        }
                    }
                    NavigationLink { AccessoryDetailView(accessory: existing) } label: {
                        AccessoryRow(accessory: existing)
                    }
                }
            }
            Section {
                Button("Yeni aksesuar oluştur", systemImage: "plus") { draft = incoming }
                if onSave == nil { Button("Tekrar tara", systemImage: "qrcode.viewfinder") { self.scan = nil; search = "" } }
            }
            if !missing.isEmpty {
                Section("Kodu bir cihaza ekle") {
                    ForEach(missing) { item in
                        Button {
                            var linked = AccessoryDraft(accessory: item)
                            linked.attachLabel(scan)
                            editing = item
                            draft = linked
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                let score = incoming.matchScore(for: item)
                                if score > 0 {
                                    Label(score == 2 ? "Seri numarası eşleşiyor" : "Aynı model · Cihazı doğrula",
                                          systemImage: score == 2 ? "checkmark.seal" : "magnifyingglass")
                                        .foregroundStyle(Color.accentColor).font(.caption.bold())
                                }
                                AccessoryRow(accessory: item)
                                Text([item.homeName ?? "", item.room].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Kodu eksik cihazlarda ara")
        .navigationTitle("Kod bulundu")
        .toolbar { cancel }
    }
}
