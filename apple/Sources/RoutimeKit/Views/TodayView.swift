import SwiftUI

/// Tela Hoje: a "sala de trabalho" aberta o dia todo. Mac: três colunas (tarefas, diário, estante). iPhone: rolagem única.
struct TodayView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var showingNew = false
    @State private var showingClose = false
    @State private var showingDisruption = false
    @State private var showingSettings = false

    var body: some View {
        GeometryReader { geo in
            if geo.size.width > 900 { wide } else { compact }
        }
        .background(Color.windowBackground)
        .navigationTitle(Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide)))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem {
                Button { showingNew = true } label: { Label("Nova tarefa", systemImage: "plus") }
                    .keyboardShortcut("n", modifiers: .command)
            }
            #if os(iOS)
            ToolbarItem(placement: .topBarLeading) {
                Button { showingSettings = true } label: { Label("Ajustes", systemImage: "gearshape") }
            }
            #endif
            #if os(macOS)
            ToolbarItem {
                Button { showingDisruption = true } label: { Label("Imprevisto", systemImage: "bolt") }
                    .keyboardShortcut("i", modifiers: [.command, .shift])
            }
            #else
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Imprevisto", systemImage: "bolt") { showingDisruption = true }
                    Button("Atualizar", systemImage: "arrow.clockwise") { Task { await store.refresh() } }
                } label: { Label("Mais", systemImage: "ellipsis.circle") }
            }
            #endif
            ToolbarItem {
                Button { showingClose = true } label: { Label("Fechar o dia", systemImage: "moon.stars") }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
            }
            #if os(macOS)
            ToolbarItem {
                Button { Task { await store.refresh() } } label: { Label("Atualizar", systemImage: "arrow.clockwise") }
                    .keyboardShortcut("r", modifiers: .command)
            }
            #endif
        }
        .sheet(isPresented: $showingNew) { NewTaskSheet() }
        .sheet(isPresented: $showingClose) { CloseDaySheet() }
        .sheet(isPresented: $showingDisruption) { DisruptionSheet() }
        .sheet(isPresented: $showingSettings) { NavigationStack { SettingsView() }.environment(store) }
        .task { await store.refresh() }
        .refreshable { await store.refresh() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            #if os(macOS)
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide)).font(.title2.weight(.semibold))
            #endif
            if store.isDemo {
                Label("Modo demonstração. Configure o servidor em Ajustes.", systemImage: "info.circle")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let error = store.error {
                Label(error, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Coluna esquerda: foco preso a uma tarefa, listas num painel só, música em uma linha, barra do saldo.
    private var left: some View {
        VStack(spacing: 12) {
            FocusCard()
            TaskListCard { showingNew = true }
            MusicLine()
            BalanceCard(balance: store.day.balance, agentMinutes: store.day.agentMinutes, areas: store.areas)
        }
    }

    private var right: some View { HandPanel() }

    private var wide: some View {
        VStack(spacing: 12) {
            header
            HStack(alignment: .top, spacing: 12) {
                ScrollView { left }.frame(width: 340)
                DiaryView()
                ScrollView { right }.frame(width: 260)
            }
        }
        .padding(16)
    }

    @State private var phoneTab = 0

    /// iPhone: seletor Mesa, Diário, À mão.
    private var compact: some View {
        VStack(spacing: 0) {
            Picker("", selection: $phoneTab) {
                Text("Mesa").tag(0); Text("Diário").tag(1); Text("À mão").tag(2)
            }
            .pickerStyle(.segmented).padding(.horizontal, 16).padding(.top, 8)
            ScrollView {
                VStack(spacing: 12) {
                    header
                    switch phoneTab {
                    case 0: left
                    case 1: DiaryView().frame(minHeight: 520)
                    default: right
                    }
                }
                .padding(16)
            }
        }
    }
}

struct NewTaskSheet: View {
    @Environment(RoutimeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var areaId = 0
    @State private var minutes = 30
    @State private var weight = Weight.medium
    @State private var urgency = Urgency.today

    var body: some View {
        NavigationStack {
            Form {
                TextField("Título", text: $title)
                Picker("Área da vida", selection: $areaId) {
                    ForEach(store.areas.filter { $0.archived != true }) { Text($0.name).tag($0.id) }
                }
                Stepper("Duração: \(Dates.hm(minutes))", value: $minutes, in: 5...600, step: 5)
                Picker("Peso", selection: $weight) { ForEach(Weight.allCases, id: \.self) { Text($0.title).tag($0) } }
                Picker("Urgência", selection: $urgency) { ForEach(Urgency.allCases, id: \.self) { Text($0.title).tag($0) } }
            }
            .formStyle(.grouped)
            .navigationTitle("Nova tarefa")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Adicionar") {
                        Task { await store.addTask(title: title, areaId: areaId, minutes: minutes, weight: weight, urgency: urgency); dismiss() }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .frame(minWidth: 380, minHeight: 360)
        .onAppear { if areaId == 0 { areaId = store.areas.first { $0.slug != "sono" }?.id ?? store.areas.first?.id ?? 0 } }
    }
}
