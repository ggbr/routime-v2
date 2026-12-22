import SwiftUI

/// Saldo de 24h: só a barra por área e "X livres". A lista detalhada fica na tela de Semana/Papéis.
struct BalanceCard: View {
    var balance: Balance
    var agentMinutes: Int?
    var areas: [LifeArea]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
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
            .frame(height: 8)
            HStack {
                Text("\(Dates.hm(balance.free)) livres").font(.footnote.weight(.medium)).monospacedDigit()
                Spacer()
                if let agentMinutes, agentMinutes > 0 {
                    Label("agentes \(Dates.hm(agentMinutes))", systemImage: "cpu").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
