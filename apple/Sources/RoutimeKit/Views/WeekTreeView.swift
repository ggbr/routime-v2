import SwiftUI

/// Árvore da semana: um galho por papel, uma folha por dia cuidado, folha tracejada para dia sem rega, um fruto por entrega.
struct WeekTreeView: View {
    @Environment(RoutimeStore.self) private var store

    private struct Branch: Identifiable {
        var id: Int; var name: String; var color: Color
        var leaves: [Bool?]   // true cuidado, false sem rega, nil não previsto
        var fruits: Int
    }

    private var branches: [Branch] {
        var rows: [Int: Branch] = [:]
        for h in store.habitsWeek {
            let areaId = store.habits.first { $0.id == h.habitId }?.lifeAreaId ?? 2
            let area = store.area(areaId)
            var b = rows[areaId] ?? Branch(id: areaId, name: area?.name ?? "Papel", color: Color(hex: area?.color ?? "#30D158"), leaves: [], fruits: 0)
            let today = Dates.string()
            for d in h.days where d.scheduled {
                if d.status == "done" || d.status == "minimal" { b.leaves.append(true) }
                else if d.date < today { b.leaves.append(false) }
                else { b.leaves.append(nil) }
            }
            rows[areaId] = b
        }
        for f in store.fruits.areas {
            var b = rows[f.lifeAreaId] ?? Branch(id: f.lifeAreaId, name: f.name, color: Color(hex: f.color), leaves: [], fruits: 0)
            b.fruits = f.delivered
            rows[f.lifeAreaId] = b
        }
        return rows.values.sorted { $0.id < $1.id }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Card("Árvore da semana", systemImage: "tree") {
                    Canvas { ctx, size in draw(ctx, size) }
                        .frame(height: 320)
                    Text("Cuide da árvore: cada folha é um dia cuidado; cada fruto, uma entrega.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                ForEach(store.fruits.areas) { area in
                    Card(area.name, systemImage: "circle.fill") {
                        ForEach(area.items, id: \.taskId) { item in
                            HStack {
                                Circle().fill(Color(hex: "#FFD60A")).frame(width: 8, height: 8)
                                Text(item.title)
                                Spacer()
                                Text(item.completedBy == .agent ? "agente" : "eu").foregroundStyle(.secondary).font(.caption)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color.windowBackground)
        .navigationTitle("Semana")
        .task { await store.refresh() }
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        let base = CGPoint(x: size.width / 2, y: size.height - 8)
        var trunk = Path(); trunk.move(to: base); trunk.addLine(to: CGPoint(x: base.x, y: size.height * 0.45))
        ctx.stroke(trunk, with: .color(.brown), style: StrokeStyle(lineWidth: 10, lineCap: .round))
        let list = branches
        for (i, b) in list.enumerated() {
            let t = list.count > 1 ? Double(i) / Double(list.count - 1) : 0.5
            let dir: CGFloat = i % 2 == 0 ? -1 : 1
            let y = size.height * (0.72 - 0.4 * t)
            let tip = CGPoint(x: base.x + dir * (size.width * 0.38) * (0.55 + 0.45 * CGFloat(1 - t)), y: y - 40)
            var p = Path(); p.move(to: CGPoint(x: base.x, y: y + 20)); p.addQuadCurve(to: tip, control: CGPoint(x: base.x + dir * 40, y: y - 10))
            ctx.stroke(p, with: .color(.brown), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            for (j, leaf) in b.leaves.enumerated() {
                let f = CGFloat(j + 1) / CGFloat(b.leaves.count + 1)
                let pos = CGPoint(x: base.x + (tip.x - base.x) * f, y: (y + 20) + (tip.y - (y + 20)) * f - (j % 2 == 0 ? 12 : -12))
                let r = CGRect(x: pos.x - 7, y: pos.y - 5, width: 14, height: 10)
                let shape = Path(ellipseIn: r)
                switch leaf {
                case true?: ctx.fill(shape, with: .color(b.color))
                case false?: ctx.stroke(shape, with: .color(b.color.opacity(0.7)), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                case nil: ctx.fill(shape, with: .color(b.color.opacity(0.25)))
                }
            }
            for k in 0..<b.fruits {
                let c = CGPoint(x: tip.x + CGFloat(k) * 14 * -dir, y: tip.y + 12)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)), with: .color(Color(hex: "#FFD60A")))
            }
            ctx.draw(Text(b.name).font(.caption2).foregroundStyle(.secondary), at: CGPoint(x: tip.x, y: tip.y - 14))
        }
    }
}
