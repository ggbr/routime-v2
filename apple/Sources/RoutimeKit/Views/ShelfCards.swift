import SwiftUI
import Combine
#if os(iOS)
import ActivityKit
#endif

/// Foco preso a uma tarefa: papel, nome, cronômetro, progresso, Pausar e Concluir.
struct FocusCard: View {
    @Environment(RoutimeStore.self) private var store
    @State private var minutes = 25
    @State private var remaining = 25 * 60
    @State private var running = false
    @State private var started = false
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        let task = store.focusTask
        Card("Foco", systemImage: "timer") {
            Menu {
                ForEach(store.myTasks.filter { !$0.isDone }) { t in
                    Button(t.title) { store.focusTaskId = t.id }
                }
            } label: {
                HStack(spacing: 6) {
                    AreaDot(area: task?.area)
                    Text(task?.title ?? "Escolher tarefa").lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2)
                }
            }
            #if os(macOS)
            .menuStyle(.borderlessButton)
            #endif
            .fixedSize()
            Text(String(format: "%d:%02d", remaining / 60, remaining % 60))
                .font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
            HStack {
                if started { Text("de \(minutes):00").font(.caption).foregroundStyle(.secondary) }
                Spacer()
                Picker("Minutos", selection: $minutes) { ForEach([15, 25, 45, 60], id: \.self) { Text("\($0) min").tag($0) } }
                    .labelsHidden().fixedSize()
                    .onChange(of: minutes) { _, new in if !running { remaining = new * 60 } }
            }
            ProgressView(value: Double(minutes * 60 - remaining), total: Double(minutes * 60))
            HStack {
                if started {
                    Button(running ? "Pausar" : "Retomar") { running.toggle(); updateActivity() }
                        .buttonStyle(CapsuleButtonStyle())
                    Button("Concluir") {
                        if let task { Task { await store.toggle(task) } }
                        running = false; started = false; remaining = minutes * 60; updateActivity()
                    }
                    .buttonStyle(CapsuleButtonStyle(prominent: true)).disabled(task == nil)
                } else {
                    Button("Iniciar") {
                        Notifier.shared.requestAuthorization()
                        started = true; running = true; updateActivity()
                    }
                    .buttonStyle(CapsuleButtonStyle(prominent: true))
                }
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
        let title = store.focusTask?.title ?? "Foco"
        Task {
            for a in Activity<FocusAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) }
            if running {
                let end = Date().addingTimeInterval(TimeInterval(remaining))
                _ = try? Activity.request(attributes: FocusAttributes(title: title),
                                          content: .init(state: .init(endsAt: end), staleDate: end))
            }
        }
        #endif
    }
}

/// Painel único "À mão": atalhos (⌥1…), cofre, lembrete.
struct HandPanel: View {
    @Environment(RoutimeStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var showingVault = false
    @State private var showingLinks = false

    var body: some View {
        @Bindable var store = store
        Card("À mão", systemImage: "link") {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(store.links.prefix(9).enumerated()), id: \.element.id) { i, link in
                    Button { if let url = URL(string: link.url) { openURL(url) } } label: {
                        HStack { Text(link.title); Spacer(); Text("⌥\(i + 1)").font(.caption).foregroundStyle(.secondary) }
                    }
                    .buttonStyle(.plain)
                    #if os(macOS)
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .option)
                    #endif
                }
            }
            Divider()
            Button { showingVault = true } label: { Label("Cofre", systemImage: "lock") }.buttonStyle(.plain)
            Divider()
            Label("Lembrete", systemImage: "bell").font(.subheadline).foregroundStyle(.secondary)
            TextField("Anote algo para não esquecer", text: $store.reminder, axis: .vertical).textFieldStyle(.plain)
            if let note = store.similar, let excerpt = note.excerpt, !excerpt.isEmpty {
                Divider()
                Button { Task { await store.shiftDiary(Dates.days(from: store.diaryDate, to: note.date)); store.section = .diary } } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Label("Do diário", systemImage: "book").font(.subheadline).foregroundStyle(.secondary)
                        Text(excerpt).lineLimit(2).multilineTextAlignment(.leading)
                        Text("\(DiaryTabView.pretty(note.date))\(note.reason.map { " · " + $0 } ?? "")").font(.caption).foregroundStyle(.secondary)
                    }
                }.buttonStyle(.plain)
            }
        }
        .sheet(isPresented: $showingVault) { NavigationStack { VaultView() }.environment(store).frame(minWidth: 380, minHeight: 360) }
    }
}

/// Música em uma linha.
struct MusicLine: View { var body: some View { MusicCard() } }

/// O que está esperando verificação dos agentes (usado na tela de Agentes).
struct VerificationCard: View {
    @Environment(RoutimeStore.self) private var store

    var body: some View {
        let waiting = store.agentTasks(in: .verify)
        Card("Para verificar", systemImage: "eye") {
            if waiting.isEmpty { Text("Nada esperando por você.").foregroundStyle(.secondary) }
            ForEach(waiting) { task in
                HStack {
                    AreaDot(area: task.area)
                    Text(task.title).lineLimit(2)
                    Spacer()
                    Button("Ok") { Task { await store.approve(task) } }.buttonStyle(CapsuleButtonStyle(prominent: true))
                    Button("Devolver") { Task { await store.giveBack(task, reason: "Ajustar") } }.buttonStyle(CapsuleButtonStyle())
                }
            }
        }
    }
}
