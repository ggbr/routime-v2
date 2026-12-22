import SwiftUI

struct TaskRow: View {
    var task: RoutimeTask
    var onToggle: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onToggle) {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isDone ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isDone ? "Reabrir" : "Concluir")
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title).strikethrough(task.isDone).foregroundStyle(task.isDone ? .secondary : .primary)
                HStack(spacing: 6) {
                    AreaDot(area: task.area)
                    Text(task.area?.name ?? "").font(.caption).foregroundStyle(.secondary)
                    Text("· \(Dates.hm(task.minutes))").font(.caption).foregroundStyle(.secondary)
                    if task.weight == .high { Image(systemName: "flame.fill").font(.caption).foregroundStyle(.orange) }
                }
            }
            Spacer()
        }
        .padding(.vertical, 3)
    }
}

struct TaskListCard: View {
    @Environment(RoutimeStore.self) private var store
    var onNew: () -> Void

    private var open: [RoutimeTask] { store.myTasks.filter { !$0.isDone } }
    private var now: [RoutimeTask] { open.filter { $0.urgency == .now || $0.weight == .high } }
    private var later: [RoutimeTask] { open.filter { !($0.urgency == .now || $0.weight == .high) } }

    var body: some View {
        group("Agora", systemImage: "bolt", now)
        group("Depois", systemImage: "clock", later)
        Card("Com agentes", systemImage: "cpu") {
            let tasks = store.agentTasks.filter { $0.agentStage != .ok && !$0.isDone }
            if tasks.isEmpty { Text("Nada delegado hoje.").foregroundStyle(.secondary) }
            ForEach(tasks) { t in
                HStack { AreaDot(area: t.area); Text(t.title).lineLimit(1); Spacer()
                    Text(t.agentStage?.title ?? "").font(.caption).foregroundStyle(t.agentStage == .verify ? .orange : .secondary) }
            }
        }
        let done = store.myTasks.filter { $0.isDone }
        if !done.isEmpty { group("Feito", systemImage: "checkmark.circle", done) }
        Button(action: onNew) { Label("Nova tarefa", systemImage: "plus") }.buttonStyle(.borderless)
    }

    @ViewBuilder private func group(_ title: String, systemImage: String, _ tasks: [RoutimeTask]) -> some View {
        Card(title, systemImage: systemImage) {
            if tasks.isEmpty { Text("Nada aqui.").foregroundStyle(.secondary) }
            ForEach(tasks) { task in
                TaskRow(task: task) { Task { await store.toggle(task) } }
                    .contextMenu {
                        Button("Delegar a um agente", systemImage: "cpu") { Task { await store.delegate(task, briefing: task.title) } }
                    }
            }
        }
    }
}
