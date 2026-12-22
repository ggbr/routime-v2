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
            Section {
                ForEach(store.metrics) { m in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack { AreaDot(area: store.area(m.lifeAreaId)); Text(m.name).font(.headline); Spacer()
                            Text("\(m.doneByMe + m.doneByAgent) feitas").foregroundStyle(.secondary).monospacedDigit() }
                        GeometryReader { geo in
                            let biggest = CGFloat(max(1, store.metrics.map { $0.doneByMe + $0.doneByAgent }.max() ?? 1))
                            let color = Color(hex: store.area(m.lifeAreaId)?.color ?? "#8E8E93")
                            HStack(spacing: 0) {
                                Rectangle().fill(color).frame(width: geo.size.width * CGFloat(m.doneByMe) / biggest)
                                Rectangle().fill(color.opacity(0.35)).frame(width: geo.size.width * CGFloat(m.doneByAgent) / biggest)
                                Spacer(minLength: 0)
                            }.clipShape(Capsule())
                        }.frame(height: 8)
                        Text("Você \(m.doneByMe) · Agentes \(m.doneByAgent)").font(.caption).foregroundStyle(.secondary)
                    }.padding(.vertical, 2)
                }
            } header: { Text("Semana por papel").textCase(nil) }
            Section {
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
            } header: { Text("Papéis").textCase(nil) }
            #if os(iOS)
            Section {
                HStack {
                    TextField("Nome", text: $newName)
                    Button("Adicionar") {
                        let color = palette[store.areas.count % palette.count]
                        Task { await store.addArea(name: newName, color: color); newName = "" }
                    }.disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: { Text("Novo papel").textCase(nil) }
            #endif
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
