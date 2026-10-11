import SwiftUI

/// Yeni aksesuar ekleme akışı: önce tarama (isteğe bağlı), sonra form.
struct AddAccessoryFlow: View {
    enum Mode: String, Identifiable {
        case scan
        case manual

        var id: String { rawValue }
    }

    let mode: Mode

    @Environment(\.dismiss) private var dismiss
    @State private var draft: AccessoryDraft?

    var body: some View {
        NavigationStack {
            if let draft {
                AccessoryFormView(draft: draft, editing: nil)
            } else if mode == .scan {
                ScannerView { result in
                    withAnimation {
                        draft = AccessoryDraft(scan: result)
                    }
                } onManualEntry: {
                    withAnimation {
                        draft = AccessoryDraft()
                    }
                }
                .navigationTitle("Kod tara")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Vazgeç") { dismiss() }
                    }
                }
            } else {
                AccessoryFormView(draft: AccessoryDraft(), editing: nil)
            }
        }
    }
}
