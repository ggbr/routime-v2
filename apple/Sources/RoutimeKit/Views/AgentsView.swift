import SwiftUI

/// Quadro dos agentes: cinco colunas dividem a largura (Mac); no iPhone, um estágio por vez.
struct AgentsView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var phoneStage = AgentStage.verify
    @State private var verifying: RoutimeTask?

    var body: some View {
        VStack(spacing: 12) {
            banner
            #if os(macOS)
            HStack(alignment: .top, spacing: 12) {
                ForEach(AgentStage.allCases) { stage in column(stage) }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            #else
            Picker("", selection: $phoneStage) { ForEach(AgentStage.allCases) { Text($0.title).tag($0) } }
                .pickerStyle(.menu)
            ScrollView { column(phoneStage) }
            #endif
        }
        .padding(16)
        .background(Color.windowBackground)
        .navigationTitle("Agentes")
        .sheet(item: $verifying) { VerifySheet(task: $0) }
        .task { await store.refresh() }
    }

    @ViewBuilder private var banner: some View {
        let n = store.agentTasks(in: .verify).count
        if n > 0 {
            Label("\(n) \(n == 1 ? "entrega espera" : "entregas esperam") por você", systemImage: "eye")
                .font(.callout.weight(.medium)).foregroundStyle(.orange)
                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func column(_ stage: AgentStage) -> some View {
        let tasks = store.agentTasks(in: stage)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(stage.title).font(.headline)
                Text("\(tasks.count)").foregroundStyle(.secondary)
            }
            ForEach(tasks) { task in
                Button { if stage == .verify { verifying = task } } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(task.title).multilineTextAlignment(.leading)
                        HStack { AreaDot(area: task.area); Text(task.area?.name ?? "").font(.caption).foregroundStyle(.secondary) }
                        Text("cerca de \(task.verifyMinutes ?? 10) min seus").font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            if tasks.isEmpty { Text("Vazio").foregroundStyle(.tertiary).font(.callout) }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(8)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Verificar entrega: dar ok ou devolver com motivo (obrigatório).
struct VerifySheet: View {
    @Environment(RoutimeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var task: RoutimeTask
    @State private var reason = ""

    var body: some View {
        NavigationStack {
            Form {
                Section { Text(task.title).font(.headline)
                    if let b = task.briefing { Text(b).foregroundStyle(.secondary) }
                    if let c = task.doneCriteria { Label(c, systemImage: "checkmark.seal") } }
                Section("Devolver") { TextField("Motivo (obrigatório para devolver)", text: $reason, axis: .vertical) }
            }
            .formStyle(.grouped)
            .navigationTitle("Verificar entrega")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fechar") { dismiss() } }
                ToolbarItem(placement: .secondaryAction) {
                    Button("Devolver") { Task { await store.giveBack(task, reason: reason); dismiss() } }
                        .buttonBorderShape(.capsule).disabled(reason.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Dar ok") { Task { await store.approve(task); dismiss() } }
                }
            }
        }
        .frame(minWidth: 420, minHeight: 320)
    }
}
