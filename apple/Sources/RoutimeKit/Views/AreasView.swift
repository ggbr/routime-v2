import SwiftUI

/// Papéis (áreas da vida): renomear, juntar um papel em outro sem perder histórico, arquivar.
struct AreasView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var newName = ""
    @State private var renaming: LifeArea?
    @State private var renameText = ""
    private let palette = ["#FF375F", "#32ADE6", "#5E5CE6", "#FF9F0A", "#30D158", "#BF5AF2", "#FFD60A"]

    var body: some View {
        List {
            Section("Papéis") {
                ForEach(store.areas.filter { $0.archived != true }) { area in
                    HStack {
                        Circle().fill(Color(hex: area.color)).frame(width: 12, height: 12)
                        Text(area.name)
                        Spacer()
                        Text(Dates.hm(store.day.balance.byArea.first { $0.lifeAreaId == area.id }?.minutes ?? 0))
                            .foregroundStyle(.secondary).monospacedDigit()
                    }
                    .contextMenu {
                        Button("Renomear", systemImage: "pencil") { renaming = area; renameText = area.name }
                        Menu("Juntar em…", systemImage: "arrow.triangle.merge") {
                            ForEach(store.areas.filter { $0.id != area.id && $0.archived != true }) { other in
                                Button(other.name) { Task { await store.mergeArea(area, into: other) } }
                            }
                        }
                        Button("Arquivar", systemImage: "archivebox") { Task { await store.archiveArea(area) } }
                    }
                }
            }
            Section("Novo papel") {
                HStack {
                    TextField("Nome", text: $newName)
                    Button("Adicionar") {
                        let color = palette[store.areas.count % palette.count]
                        Task { await store.addArea(name: newName, color: color); newName = "" }
                    }.disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .navigationTitle("Papéis")
        .alert("Renomear papel", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Nome", text: $renameText)
            Button("Salvar") { if let a = renaming { Task { await store.renameArea(a, to: renameText) } }; renaming = nil }
            Button("Cancelar", role: .cancel) { renaming = nil }
        }
        .task { await store.refresh() }
    }
}
