import SwiftUI

public enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case today, week, areas, habits, diary, agents, metrics, settings
    public var id: String { rawValue }
    /// Seção inicial; `-screen agents` na linha de comando abre direto nela (usado nas capturas de tela).
    static var launch: AppSection { AppSection(rawValue: UserDefaults.standard.string(forKey: "screen") ?? "") ?? .today }
    /// iPhone: Dia, Semana, Papéis e Agentes. Hábitos, Diário, Métricas e Ajustes ficam dentro delas.
    static let sidebar: [AppSection] = [.today, .week, .areas, .habits, .diary, .agents, .settings]
    static let phoneTabs: [AppSection] = [.today, .week, .areas, .agents]
    var title: String {
        switch self { case .today: "Hoje"; case .week: "Semana"; case .areas: "Papéis"; case .habits: "Hábitos"; case .diary: "Diário"; case .agents: "Agentes"; case .metrics: "Métricas"; case .settings: "Ajustes" }
    }
    var icon: String {
        switch self { case .today: "sun.max"; case .week: "tree"; case .areas: "person.2"; case .habits: "leaf"; case .diary: "book"; case .agents: "cpu"; case .metrics: "chart.bar"; case .settings: "gearshape" }
    }
}

/// Raiz compartilhada: barra lateral no Mac, abas no iPhone.
public struct RoutimeRoot: View {
    @State private var store: RoutimeStore

    public init(store: RoutimeStore) { _store = State(initialValue: store) }

    public var body: some View {
        @Bindable var store = store
        Group {
            #if os(macOS)
            NavigationSplitView {
                List(AppSection.sidebar, selection: Binding<AppSection?>(get: { store.section }, set: { if let v = $0 { store.section = v } })) { s in
                    Label(s.title, systemImage: s.icon).tag(s)
                }
                .navigationSplitViewColumnWidth(min: 160, ideal: 180)
            } detail: {
                NavigationStack { detail(store.section) }
            }
            #else
            TabView(selection: Binding(get: { store.section }, set: { store.section = $0 })) {
                ForEach(AppSection.phoneTabs) { s in
                    NavigationStack { phoneDetail(s) }
                        .tabItem { Label(s.title, systemImage: s.icon) }
                        .tag(s)
                }
            }
            #endif
        }
        .overlay { if store.locked { LockOverlay() } }
        .task {
            Notifier.shared.onOpenAgents = { store.section = .agents }
            Notifier.shared.setUp()
            if store.locked { await store.unlock() }
        }
        .environment(store)
        .environment(\.locale, Locale(identifier: "pt_BR"))
        .tint(.blue)
        .preferredColorScheme(store.colorScheme)
        .sheet(isPresented: $store.showPalette) { CommandPalette().environment(store) }
        .sheet(isPresented: Binding(get: { store.needsEntry }, set: { _ in })) { EntryView().environment(store).interactiveDismissDisabled() }
    }

    /// No iPhone, seções relacionadas aparecem num seletor no topo.
    @ViewBuilder private func phoneDetail(_ s: AppSection) -> some View {
        switch s {
        case .areas: SegmentedHost(options: [(AppSection.areas, "Papéis"), (.habits, "Hábitos"), (.diary, "Diário")]) { detail($0) }
        default: detail(s)
        }
    }

    @ViewBuilder private func detail(_ s: AppSection) -> some View {
        switch s {
        case .today: TodayView()
        case .week: WeekHost()
        case .areas: AreasView()
        case .habits: HabitsView()
        case .diary: DiaryTabView()
        case .agents: AgentsView()
        case .metrics: MetricsView()
        case .settings: SettingsView()
        }
    }
}

struct SegmentedHost<Content: View>: View {
    var options: [(AppSection, String)]
    @State private var current: AppSection
    @ViewBuilder var content: (AppSection) -> Content

    init(options: [(AppSection, String)], @ViewBuilder content: @escaping (AppSection) -> Content) {
        self.options = options; self.content = content
        _current = State(initialValue: options[0].0)
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $current) { ForEach(options, id: \.0) { Text($0.1).tag($0.0) } }
                .pickerStyle(.segmented).labelsHidden().padding(.horizontal, 16).padding(.top, 8)
            content(current)
        }
    }
}

struct LockOverlay: View {
    @Environment(RoutimeStore.self) private var store
    var body: some View {
        ZStack {
            Rectangle().fill(.regularMaterial).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "lock.fill").font(.largeTitle)
                Button("Desbloquear") { Task { await store.unlock() } }.buttonStyle(.borderedProminent)
            }
        }
    }
}
