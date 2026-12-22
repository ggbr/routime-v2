import SwiftUI

/// Novo hábito: mostra a reserva no saldo antes de criar.
struct NewHabitSheet: View {
    @Environment(RoutimeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var areaId = 0
    @State private var minutes = 30
    @State private var weekdays: Set<Int> = [1, 2, 3, 4, 5]
    @State private var minimalTitle = ""
    @State private var minimalMinutes = 5
    private let labels = ["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"]

    private var weeklyMinutes: Int { minutes * weekdays.count }
    private var fits: Bool { minutes <= store.day.balance.free }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome (ex.: Correr)", text: $name)
                Picker("Área que recebe o tempo", selection: $areaId) {
                    ForEach(store.areas.filter { $0.archived != true }) { Text($0.name).tag($0.id) }
                }
                Stepper("Duração: \(Dates.hm(minutes))", value: $minutes, in: 5...240, step: 5)
                HStack {
                    ForEach(0..<7, id: \.self) { i in
                        Toggle(labels[i], isOn: Binding(get: { weekdays.contains(i) }, set: { if $0 { weekdays.insert(i) } else { weekdays.remove(i) } }))
                            .toggleStyle(.button)
                    }
                }
                Section("Versão mínima (para dia cheio)") {
                    TextField("Ex.: Caminhar 10 min", text: $minimalTitle)
                    Stepper("Mínimo: \(Dates.hm(minimalMinutes))", value: $minimalMinutes, in: 5...60, step: 5)
                }
                Section("Prévia da reserva") {
                    Label("\(Dates.hm(minutes)) por dia reservados; \(Dates.hm(weeklyMinutes)) por semana", systemImage: "hourglass")
                    if !fits { Label("Não cabe no saldo livre de hoje (\(Dates.hm(store.day.balance.free))).", systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Novo hábito")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Criar") {
                        let h = APIClient.NewHabit(name: name, minutes: minutes, weekdays: weekdays.sorted(), lifeAreaId: areaId,
                                                   minimalTitle: minimalTitle.isEmpty ? nil : minimalTitle,
                                                   minimalMinutes: minimalTitle.isEmpty ? nil : minimalMinutes)
                        Task { await store.addHabit(h); dismiss() }
                    }.disabled(name.isEmpty || weekdays.isEmpty || store.isDemo)
                }
            }
        }
        .frame(minWidth: 420, minHeight: 520)
        .onAppear { if areaId == 0 { areaId = store.areas.first { $0.slug == "eu" }?.id ?? store.areas.first?.id ?? 0 } }
    }
}
