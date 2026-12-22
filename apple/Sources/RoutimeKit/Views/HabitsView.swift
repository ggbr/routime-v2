import SwiftUI

/// Hábitos: reservam bloco no saldo do dia. Em dia cheio, oferece a versão mínima.
struct HabitsView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var showingNew = false
    private let days = ["S", "T", "Q", "Q", "S", "S", "D"]

    /// 0 = domingo … 6 = sábado, para uma data "yyyy-MM-dd".
    static func weekday(_ date: String) -> Int {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: date) else { return -1 }
        return Calendar(identifier: .gregorian).component(.weekday, from: d) - 1
    }

    var body: some View {
        List {
            ForEach(store.habits) { habit in
                let area = store.area(habit.lifeAreaId)
                let color = Color(hex: area?.color ?? "#30D158")
                let week = store.habitsWeek.first { $0.habitId == habit.id }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        AreaDot(area: area)
                        Text(habit.name).font(.headline)
                        Spacer()
                        if let streak = habit.streak, streak > 0 { Text("\(streak) dias seguidos").font(.caption).foregroundStyle(.secondary) }
                    }
                    HStack(spacing: 6) {
                        ForEach(Array(days.enumerated()), id: \.offset) { i, label in
                            let wd = (i + 1) % 7   // segunda = 1 … domingo = 0
                            let day = week?.days.first { Self.weekday($0.date) == wd }
                            let planned = habit.weekdays.contains(wd)
                            let done = day?.status == "done" || day?.status == "minimal"
                            let isToday = day?.date == Dates.string()
                            Text(label).font(.caption2.weight(.semibold)).frame(width: 24, height: 24)
                                .foregroundStyle(done ? Color.white : Color.primary)
                                .background(Circle().fill(done ? color : Color.clear))
                                .overlay(Circle().stroke(isToday ? Color.accentColor : (planned ? color.opacity(0.8) : Color.clear), lineWidth: isToday ? 2 : 1))
                        }
                        Spacer()
                        Text(Dates.hm(habit.minutes)).foregroundStyle(.secondary)
                    }
                    HStack {
                        Button("Feito") { Task { await store.logHabit(habit, status: "done") } }.buttonStyle(CapsuleButtonStyle(prominent: true))
                        if let min = habit.minimalTitle {
                            Button("Mínimo: \(min)") { Task { await store.logHabit(habit, status: "minimal") } }.buttonStyle(CapsuleButtonStyle())
                        }
                        Button("Pular") { Task { await store.logHabit(habit, status: "skipped") } }.buttonStyle(CapsuleButtonStyle())
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .overlay {
            if store.habits.isEmpty {
                ContentUnavailableView("Sem hábitos ainda", systemImage: "leaf",
                                       description: Text("Crie o primeiro com o botão +."))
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
