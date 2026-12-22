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

    var body: some View {
        Card("Minhas tarefas", systemImage: "checklist") {
            ForEach(store.myTasks) { task in
                TaskRow(task: task) { Task { await store.toggle(task) } }
                    .contextMenu {
                        Button("Delegar a um agente", systemImage: "cpu") {
                            Task { await store.delegate(task, briefing: task.title) }
                        }
                    }
            }
            Button(action: onNew) { Label("Nova tarefa", systemImage: "plus") }
                .buttonStyle(.borderless)
        }
    }
}
