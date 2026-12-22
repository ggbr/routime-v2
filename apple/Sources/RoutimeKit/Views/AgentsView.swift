import SwiftUI

/// Mini Kanban dos agentes: Para delegar → Com o agente → Verificar → Devolvida → Ok.
struct AgentsView: View {
    @Environment(RoutimeStore.self) private var store

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(AgentStage.allCases) { stage in column(stage) }
            }
            .padding(16)
        }
        .background(Color.windowBackground)
        .navigationTitle("Agentes")
        .task { await store.refresh() }
    }

    private func column(_ stage: AgentStage) -> some View {
        let tasks = store.agentTasks(in: stage)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(stage.title).font(.headline)
                Text("\(tasks.count)").foregroundStyle(.secondary)
            }
            ForEach(tasks) { task in
                VStack(alignment: .leading, spacing: 6) {
                    Text(task.title)
                    HStack { AreaDot(area: task.area); Text(task.area?.name ?? "").font(.caption).foregroundStyle(.secondary) }
                    if stage == .verify {
                        HStack {
                            Button("Ok") { Task { await store.approve(task) } }.buttonStyle(.borderedProminent)
                            Button("Devolver") { Task { await store.giveBack(task, reason: "Ajustar") } }
                        }.controlSize(.small)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            if tasks.isEmpty { Text("Vazio").foregroundStyle(.tertiary).font(.callout) }
        }
        .frame(width: 240, alignment: .topLeading)
    }
}
