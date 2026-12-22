import SwiftUI

struct TaskRow: View {
    var task: RoutimeTask
    var focused = false
    var onToggle: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onToggle) {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isDone ? Color.green : .secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isDone ? "Reabrir" : "Concluir")
            VStack(alignment: .leading, spacing: 1) {
                Text(task.title).strikethrough(task.isDone).foregroundStyle(task.isDone ? .secondary : .primary)
                HStack(spacing: 6) {
                    AreaDot(area: task.area)
                    Text(task.area?.name ?? "").font(.caption).foregroundStyle(.secondary)
                    Text(Dates.clock(task.minutes)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(.vertical, 3).padding(.horizontal, 6)
        .background(focused ? Color.accentColor.opacity(0.10) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// Agora, Depois, Com agentes e Feito num painel só.
struct TaskListCard: View {
    @Environment(RoutimeStore.self) private var store
    var onNew: () -> Void

    private var open: [RoutimeTask] { store.myTasks.filter { !$0.isDone } }
    private var now: [RoutimeTask] { open.filter { $0.urgency == .now || $0.weight == .high } }
    private var later: [RoutimeTask] { open.filter { !($0.urgency == .now || $0.weight == .high) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            section("Agora", now)
            section("Depois", later)
            VStack(alignment: .leading, spacing: 4) {
                header("Com agentes")
                let tasks = store.agentTasks.filter { $0.agentStage != .ok && !$0.isDone }
                if tasks.isEmpty { Text("Nada delegado hoje.").font(.callout).foregroundStyle(.tertiary) }
                ForEach(tasks) { t in
                    HStack { AreaDot(area: t.area); Text(t.title).lineLimit(1); Spacer()
                        Text(t.agentStage?.title ?? "").font(.caption).foregroundStyle(t.agentStage == .verify ? .orange : .secondary) }
                }
            }
            let done = store.myTasks.filter { $0.isDone }
            DisclosureGroup("Feito (\(done.count))") {
                ForEach(done) { t in TaskRow(task: t) { Task { await store.toggle(t) } } }
            }
            .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            Button(action: onNew) { Label("Nova tarefa", systemImage: "plus") }.buttonStyle(.borderless)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func header(_ t: String) -> some View {
        Text(t).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
    }

    @ViewBuilder private func section(_ title: String, _ tasks: [RoutimeTask]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            header(title)
            if tasks.isEmpty { Text("Nada aqui.").font(.callout).foregroundStyle(.tertiary) }
            ForEach(tasks) { task in
                TaskRow(task: task, focused: task.id == store.focusTask?.id && !task.isDone) { Task { await store.toggle(task) } }
                    .contextMenu {
                        Button("Delegar a um agente", systemImage: "cpu") { Task { await store.delegate(task, briefing: task.title) } }
                    }
            }
        }
    }
}
