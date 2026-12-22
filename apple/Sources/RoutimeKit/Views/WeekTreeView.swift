import SwiftUI

/// Semana: Plantar (carga dos sete dias), Colher (quem fez o quê) e Árvore.
struct WeekHost: View {
    enum Mode: String, CaseIterable, Identifiable { case plant = "Plantar", harvest = "Colher", tree = "Árvore"; var id: String { rawValue } }
    @State private var mode = Mode.plant

    var body: some View {
        VStack(spacing: 0) {
            ModePicker(options: Mode.allCases, title: { $0.rawValue }, selection: $mode).padding(.vertical, 10)
            switch mode {
            case .plant: PlantView()
            case .harvest: MetricsView()
            case .tree: WeekTreeView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.windowBackground)
        .navigationTitle("Semana")
    }
}

/// Plantar: sete colunas com a carga de cada dia contra o limite de trabalho.
struct PlantView: View {
    @Environment(RoutimeStore.self) private var store
    private let names = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(Array(store.weekPlan.enumerated()), id: \.element.id) { i, d in
                        VStack(spacing: 6) {
                            Text(names[i]).font(.callout.weight(d.date == Dates.string() ? .bold : .regular))
                            GeometryReader { geo in
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 8).fill(.quaternary)
                                    RoundedRectangle(cornerRadius: 8).fill(d.over ? Color.red : (Double(d.planned) / Double(max(d.limit, 1)) >= 0.85 ? Color.orange : Color.accentColor))
                                        .frame(height: geo.size.height * min(1, CGFloat(d.planned) / CGFloat(max(d.limit, 1))))
                                }
                            }
                            .frame(height: 60)
                            Text("\(Dates.hm(d.planned)) de \(Dates.hm(d.limit))").font(.caption2.monospacedDigit()).foregroundStyle(d.over ? .red : .secondary)
                            VStack(alignment: .leading, spacing: 6) {
                                let tasks = store.weekTasks(on: d.date)
                                if tasks.isEmpty { Text("Nada plantado").font(.caption).foregroundStyle(.tertiary) }
                                ForEach(tasks) { t in
                                    HStack(spacing: 4) { AreaDot(area: t.area); Text(t.title).font(.caption).lineLimit(2) }
                                        .padding(6).frame(maxWidth: .infinity, alignment: .leading)
                                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                                        .draggable(String(t.id))
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
                        }
                        .frame(maxWidth: .infinity, alignment: .top)
                        .dropDestination(for: String.self) { items, _ in
                            guard let id = items.first.flatMap(Int.init) else { return false }
                            Task { await store.moveTask(id, to: d.date) }
                            return true
                        }
                    }
                }
                .padding(14)
                .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                if let i = store.weekPlan.firstIndex(where: { $0.over }) {
                    let over = store.weekPlan[i]
                    Label("\(["Segunda", "Terça", "Quarta", "Quinta", "Sexta", "Sábado", "Domingo"][i]) estoura o limite em \(Dates.hm(over.planned - over.limit)). Mova algo para um dia mais leve.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(16)
        }
        .background(Color.windowBackground)
        .task { await store.loadWeekPlan() }
    }
}

/// Árvore da semana: tronco no centro embaixo e cinco galhos em leque (−62°, −30°, 0°, 30°, 62°), um por papel.
struct WeekTreeView: View {
    @Environment(RoutimeStore.self) private var store

    private struct Branch: Identifiable {
        var id: Int; var name: String; var color: Color
        var leaves: [Bool?]   // true cuidado, false sem rega, nil ainda não chegou
        var fruits: Int
        var careDays: Int { leaves.filter { $0 == true }.count }
    }

    private var branches: [Branch] {
        let roles = store.areas.filter { $0.slug != "sono" && $0.archived != true }.prefix(5)
        let today = Dates.string()
        return roles.map { area in
            var leaves: [Bool?] = []
            for h in store.habitsWeek where (store.habits.first { $0.id == h.habitId }?.lifeAreaId ?? 2) == area.id {
                for d in h.days where d.scheduled {
                    if d.status == "done" || d.status == "minimal" { leaves.append(true) }
                    else if d.date < today { leaves.append(false) }
                    else { leaves.append(nil) }
                }
            }
            let fruits = store.fruits.areas.first { $0.lifeAreaId == area.id }?.delivered ?? 0
            return Branch(id: area.id, name: area.name, color: Color(hex: area.color), leaves: leaves, fruits: fruits)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Card("Árvore da semana", systemImage: "tree") {
                    Canvas { ctx, size in draw(ctx, size) }.frame(height: 380)
                    Text("Cada folha é um dia cuidado; folha tracejada, dia sem rega; cada fruto, uma entrega.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                ForEach(store.fruits.areas) { area in
                    Card(area.name, systemImage: "circle.fill", tint: Color(hex: area.color)) {
                        ForEach(area.items, id: \.taskId) { item in
                            HStack {
                                Circle().fill(Color(hex: "#FFD60A")).frame(width: 8, height: 8)
                                Text(item.title); Spacer()
                                Text(item.completedBy == .agent ? "agente" : "eu").foregroundStyle(.secondary).font(.caption)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color.windowBackground)
        .task { await store.refresh() }
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        let base = CGPoint(x: size.width / 2, y: size.height - 6)
        let top = CGPoint(x: base.x, y: size.height * 0.62)
        var trunk = Path(); trunk.move(to: base); trunk.addLine(to: top)
        ctx.stroke(trunk, with: .color(.brown), style: StrokeStyle(lineWidth: 12, lineCap: .round))
        let angles: [Double] = [-62, -30, 0, 30, 62]
        let length = min(size.height * 0.55, size.width * 0.42)
        for (i, b) in branches.enumerated() where i < angles.count {
            let a = angles[i] * .pi / 180
            let tip = CGPoint(x: top.x + CGFloat(sin(a)) * length, y: top.y - CGFloat(cos(a)) * length)
            var p = Path(); p.move(to: top); p.addLine(to: tip)
            ctx.stroke(p, with: .color(.brown), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            for (j, leaf) in b.leaves.enumerated() {
                let f = CGFloat(j + 1) / CGFloat(b.leaves.count + 1)
                let side: CGFloat = j % 2 == 0 ? 1 : -1
                let nx = CGFloat(cos(a)) * side * 9, ny = CGFloat(sin(a)) * side * 9
                let pos = CGPoint(x: top.x + (tip.x - top.x) * f + nx, y: top.y + (tip.y - top.y) * f + ny)
                let shape = Path(ellipseIn: CGRect(x: pos.x - 7, y: pos.y - 5, width: 14, height: 10))
                switch leaf {
                case true?: ctx.fill(shape, with: .color(b.color))
                case false?: ctx.stroke(shape, with: .color(b.color.opacity(0.8)), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                case nil: ctx.fill(shape, with: .color(b.color.opacity(0.25)))
                }
            }
            for k in 0..<b.fruits {
                let c = CGPoint(x: tip.x + CGFloat(k - b.fruits / 2) * 14, y: tip.y + 10)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)), with: .color(Color(hex: "#FFD60A")))
            }
            ctx.draw(Text(b.leaves.isEmpty ? (b.fruits == 0 ? b.name : "\(b.name)\n\(b.fruits) \(b.fruits == 1 ? "entrega" : "entregas")") : "\(b.name)\n\(b.careDays) de 7 dias").font(.caption2).foregroundStyle(.secondary),
                     at: CGPoint(x: min(max(tip.x, 44), size.width - 44), y: max(tip.y - 22, 14)))
        }
    }
}
