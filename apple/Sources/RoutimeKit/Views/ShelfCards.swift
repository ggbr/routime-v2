import SwiftUI
import Combine
#if os(iOS)
import ActivityKit
#endif

/// Foco com cronômetro regressivo (pomodoro simples).
struct FocusCard: View {
    @State private var minutes = 25
    @State private var remaining = 25 * 60
    @State private var running = false
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Card("Foco", systemImage: "timer") {
            Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                .font(.system(size: 40, weight: .semibold, design: .rounded)).monospacedDigit()
            HStack {
                Button(running ? "Pausar" : "Iniciar") { running.toggle(); updateActivity() }
                    .buttonStyle(.borderedProminent)
                Button("Zerar") { running = false; remaining = minutes * 60; updateActivity() }
                Spacer()
                Picker("Minutos", selection: $minutes) {
                    ForEach([15, 25, 45, 60], id: \.self) { Text("\($0) min").tag($0) }
                }
                .labelsHidden().fixedSize()
                .onChange(of: minutes) { _, new in if !running { remaining = new * 60 } }
            }
        }
        .onReceive(tick) { _ in
            guard running else { return }
            if remaining > 0 { remaining -= 1 } else { running = false; updateActivity() }
        }
    }

    /// Inicia ou encerra a atividade ao vivo (Ilha Dinâmica) no iPhone.
    private func updateActivity() {
        #if os(iOS)
        Task {
            for a in Activity<FocusAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) }
            if running {
                let end = Date().addingTimeInterval(TimeInterval(remaining))
                _ = try? Activity.request(attributes: FocusAttributes(title: "Foco"),
                                          content: .init(state: .init(endsAt: end), staleDate: end))
            }
        }
        #endif
    }
}

struct LinksCard: View {
    @Environment(RoutimeStore.self) private var store
    @Environment(\.openURL) private var openURL

    var body: some View {
        Card("À mão", systemImage: "link") {
            ForEach(store.links) { link in
                Button {
                    if let url = URL(string: link.url) { openURL(url) }
                } label: {
                    HStack { Text(link.title); Spacer(); Image(systemName: "arrow.up.right").font(.caption) }
                }
                .buttonStyle(.plain)
                .padding(.vertical, 2)
            }
        }
    }
}

/// O que está esperando verificação dos agentes.
struct VerificationCard: View {
    @Environment(RoutimeStore.self) private var store

    var body: some View {
        let waiting = store.agentTasks(in: .verify)
        Card("Para verificar", systemImage: "eye") {
            if waiting.isEmpty {
                Text("Nada esperando por você.").foregroundStyle(.secondary)
            }
            ForEach(waiting) { task in
                HStack {
                    AreaDot(area: task.area)
                    Text(task.title).lineLimit(2)
                    Spacer()
                    Button("Ok") { Task { await store.approve(task) } }.buttonStyle(.borderedProminent).controlSize(.small)
                    Button("Devolver") { Task { await store.giveBack(task, reason: "Ajustar") } }.controlSize(.small)
                }
            }
        }
    }
}
