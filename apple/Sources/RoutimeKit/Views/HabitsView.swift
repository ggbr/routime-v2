import SwiftUI

/// Hábitos: reservam bloco no saldo do dia. Em dia cheio, oferece a versão mínima.
struct HabitsView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var showingNew = false
    private let days = ["D", "S", "T", "Q", "Q", "S", "S"]

    var body: some View {
        List {
            if store.habits.isEmpty {
                ContentUnavailableView("Sem hábitos ainda", systemImage: "leaf",
                                       description: Text(store.isDemo ? "Conecte o servidor em Ajustes para ver seus hábitos." : "Crie o primeiro pelo servidor ou pela API."))
            }
            ForEach(store.habits) { habit in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        AreaDot(area: store.area(habit.lifeAreaId))
                        Text(habit.name).font(.headline)
                        Spacer()
                        if let streak = habit.streak, streak > 0 { Label("\(streak)", systemImage: "flame.fill").foregroundStyle(.orange) }
                    }
                    HStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { i in
                            Text(days[i]).font(.caption2.weight(.semibold)).frame(width: 20, height: 20)
                                .background(habit.weekdays.contains(i) ? Color.accentColor.opacity(0.2) : Color.clear, in: Circle())
                        }
                        Spacer()
                        Text(Dates.hm(habit.minutes)).foregroundStyle(.secondary)
                    }
                    HStack {
                        Button("Feito") { Task { await store.logHabit(habit, status: "done") } }.buttonStyle(.borderedProminent)
                        if let min = habit.minimalTitle {
                            Button("Mínimo: \(min)") { Task { await store.logHabit(habit, status: "minimal") } }
                        }
                        Button("Pular") { Task { await store.logHabit(habit, status: "skipped") } }
                    }.controlSize(.small)
                }
                .padding(.vertical, 4)
            }
        }
        .navigationTitle("Hábitos")
        .toolbar { ToolbarItem { Button { showingNew = true } label: { Label("Novo hábito", systemImage: "plus") } } }
        .sheet(isPresented: $showingNew) { NewHabitSheet() }
        .task { await store.refresh() }
    }
}

/// Encerrar o dia: decide o destino de cada tarefa que sobrou.
struct CloseDaySheet: View {
    @Environment(RoutimeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var actions: [Int: String] = [:]

    var body: some View {
        NavigationStack {
            Form {
                let left = store.myTasks.filter { !$0.isDone }
                if left.isEmpty { Text("Nada sobrou. Dia fechado com tudo feito.") }
                ForEach(left) { task in
                    Picker(task.title, selection: Binding(get: { actions[task.id] ?? "tomorrow" }, set: { actions[task.id] = $0 })) {
                        Text("Amanhã").tag("tomorrow"); Text("Semana").tag("week"); Text("Descartar").tag("drop")
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Fechar o dia")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fechar") {
                        let left = store.myTasks.filter { !$0.isDone }
                        Task { await store.closeDay(leftovers: left.map { ($0.id, actions[$0.id] ?? "tomorrow") }); dismiss() }
                    }
                }
            }
        }
        .frame(minWidth: 420, minHeight: 360)
    }
}
