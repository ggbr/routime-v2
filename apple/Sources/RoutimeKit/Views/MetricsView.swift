import SwiftUI
import Charts

/// Quantas tarefas eu fiz e quantas o agente fez, por área, na semana.
struct MetricsView: View {
    @Environment(RoutimeStore.self) private var store

    private struct Row: Identifiable { var id = UUID(); var area: String; var who: String; var total: Int }

    private var rows: [Row] {
        store.metrics.flatMap { m in
            [Row(area: m.name, who: "Você", total: m.doneByMe), Row(area: m.name, who: "Agentes", total: m.doneByAgent)]
        }
    }

    private func total(_ title: String, _ value: Int, minutes: Bool = false) -> some View {
        Card(title) { Text(minutes ? Dates.hm(value) : "\(value)").font(.system(.title, design: .rounded, weight: .semibold)).monospacedDigit() }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    total("Concluídas", store.metrics.reduce(0) { $0 + $1.doneByMe + $1.doneByAgent })
                    total("Por você", store.metrics.reduce(0) { $0 + $1.doneByMe })
                    total("Por agentes", store.metrics.reduce(0) { $0 + $1.doneByAgent })
                    total("Verificação", store.metrics.reduce(0) { $0 + $1.verifyMinutes }, minutes: true)
                }
                Card("Tarefas concluídas na semana", systemImage: "chart.bar") {
                    Chart(rows) { r in
                        BarMark(x: .value("Área", r.area), y: .value("Tarefas", r.total))
                            .foregroundStyle(by: .value("Quem", r.who))
                            .position(by: .value("Quem", r.who))
                    }
                    .frame(height: 220)
                }
                Card("Verificação e devoluções", systemImage: "eye") {
                    ForEach(store.metrics) { m in
                        HStack {
                            Text(m.name)
                            Spacer()
                            Text("\(Dates.hm(m.verifyMinutes)) verificando · \(m.returned) \(m.returned == 1 ? "devolvida" : "devolvidas")")
                                .foregroundStyle(.secondary).font(.callout)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color.windowBackground)
        .navigationTitle("Métricas")
        .task { await store.refresh() }
    }
}
