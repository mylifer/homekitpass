import PhotosUI
import SwiftData
import SwiftUI

struct ScanHub: View {
    @State private var mode: AddAccessoryFlow.Mode?
    @State private var importing = false
    @State private var selection: [PhotosPickerItem] = []
    @State private var queue: [Candidate] = []
    @State private var current: Candidate?
    @State private var progress = 0
    @State private var failed = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var sweeping = false

    private struct Candidate: Identifiable {
        var id = UUID()
        let number: Int
        let scan: LabelScan
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { mode = .scan } label: {
                        VStack(spacing: 14) {
                            Image(systemName: "viewfinder").font(.system(size: 92, weight: .thin))
                                .overlay {
                                    Capsule().fill(LinearGradient(colors: [.mint, .cyan, .blue], startPoint: .leading, endPoint: .trailing))
                                        .frame(width: 82,height: 4).shadow(color: .cyan, radius: 5)
                                        .offset(y: sweeping && !reduce ? 30 : (reduce ? 0 : -30))
                                }
                            Text("Kamerayı aç").font(.headline)
                        }.padding(18).frame(maxWidth: .infinity)
                    }.listRowBackground(Color.cyan.opacity(0.10))
                }
                Section {
                    Button("Apple Ev’den aktar", systemImage: "house") { importing = true }
                    Button("Elle ekle", systemImage: "keyboard") { mode = .manual }
                    PhotosPicker(selection: $selection, maxSelectionCount: 20, selectionBehavior: .ordered, matching: .images) {
                        Label("Fotoğrafları toplu tara", systemImage: "photo.stack")
                    }.disabled(!selection.isEmpty || !queue.isEmpty)
                } footer: { Text("En fazla 20 fotoğraf seç. Her fotoğrafta tek bir cihaz etiketi olsun. Sonuçları tek tek kontrol edip kaydet.") }
                if !selection.isEmpty { ProgressView("\(progress) / \(selection.count)", value: Double(progress), total: Double(selection.count)) }
                if failed > 0 { Text("\(failed) fotoğrafta kurulum kodu bulunamadı.").foregroundStyle(.secondary) }
                if !queue.isEmpty {
                    Section("İncelenecek etiketler") {
                        ForEach(queue) { entry in
                            Button {
                                current = entry
                            } label: {
                                let d = AccessoryDraft(labelScan: entry.scan)
                                Label("\(entry.number). fotoğraf · " + (d.productName.isEmpty ? d.ecosystem.displayName : d.productName),
                                      systemImage: "qrcode")
                            }.disabled(!selection.isEmpty)
                        }.onDelete { queue.remove(atOffsets: $0) }
                    }
                }
            }
            .navigationTitle("Tara")
            .onAppear {
                if !reduce { withAnimation(.easeInOut(duration: 1.7).repeatForever(autoreverses: true)) { sweeping = true } }
            }
            .onDisappear { sweeping = false }
            .onChange(of: selection) { _, picks in
                guard !picks.isEmpty else { return }
                Task {
                    progress = 0
                    failed = 0
                    for pick in picks {
                        progress += 1
                        if let data = try? await pick.loadTransferable(type: Data.self),
                           let image = UIImage(data: data), let scan = await ImageCodeReader.read(from: image).scan {
                            queue.append(Candidate(number: progress, scan: scan))
                        } else { failed += 1 }
                    }
                    selection = []
                    progress = 0
                }
            }
            .sheet(isPresented: $importing) { HomePicker() }
            .sheet(item: $mode) { AddAccessoryFlow(mode: $0) }
            .sheet(item: $current) { entry in
                AddAccessoryFlow(mode: .scan, initial: entry.scan) {
                    queue.removeAll { $0.id == entry.id }
                }
            }
        }
    }
}
