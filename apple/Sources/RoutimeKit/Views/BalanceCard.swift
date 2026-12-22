import SwiftUI

/// Saldo de 24h: quanto já está reservado e para onde (área da vida) está indo.
struct BalanceCard: View {
    var balance: Balance
    var agentMinutes: Int?
    var areas: [LifeArea]

    var body: some View {
        Card("Saldo de hoje", systemImage: "hourglass") {
            HStack(alignment: .firstTextBaseline) {
                Text(Dates.hm(balance.free)).font(.system(.title, design: .rounded, weight: .semibold))
                Text("livres de 24 h").foregroundStyle(.secondary)
                Spacer()
            }
            GeometryReader { geo in
                HStack(spacing: 1) {
                    ForEach(balance.byArea) { row in
                        let color = Color(hex: areas.first { $0.id == row.lifeAreaId }?.color ?? "#8E8E93")
                        Rectangle().fill(color)
                            .frame(width: max(2, geo.size.width * CGFloat(row.minutes) / CGFloat(balance.total)))
                    }
                    Spacer(minLength: 0)
                }
                .clipShape(Capsule())
                .background(Capsule().fill(.quaternary))
            }
            .frame(height: 10)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(balance.byArea) { row in
                    HStack {
                        AreaDot(area: areas.first { $0.id == row.lifeAreaId })
                        Text(row.name).font(.callout)
                        Spacer()
                        Text(Dates.hm(row.minutes)).font(.callout).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
            }
            if let agentMinutes, agentMinutes > 0 {
                Divider()
                Label("Agentes trabalhando: \(Dates.hm(agentMinutes)) (fora do seu saldo)", systemImage: "cpu")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}
