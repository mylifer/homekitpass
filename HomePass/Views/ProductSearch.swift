import SwiftUI

struct ProductSearch: View {
    let select: (MatterCatalog.Entry) -> Void
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    private var results: [MatterCatalog.Entry] {
        let words = query.split(separator: " ").map(String.init)
        guard !words.isEmpty else { return [] }
        return Array(MatterCatalog.entries.lazy.filter { product in
            let description = [product.vendor, product.name, product.model].joined(separator: " ")
            return words.allSatisfy { description.localizedStandardContains($0) }
        }.prefix(60))
    }

    var body: some View {
        NavigationStack {
            List(results, id: \.self) { item in
                Button {
                    select(item)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.name).font(.headline)
                        Text([item.vendor, item.model].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }.buttonStyle(.plain)
            }
            .overlay {
                if query.isEmpty {
                    ContentUnavailableView("Ürün bul", systemImage: "magnifyingglass",
                        description: Text("Etiketindeki model numarasını veya markayı yaz."))
                } else if results.isEmpty { ContentUnavailableView.search(text: query) }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Marka, model veya ürün adı")
            .navigationTitle("Ürün kataloğu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Vazgeç") { dismiss() } }
        }
    }
}
