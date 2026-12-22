import SwiftUI

public enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case today, week, areas, habits, agents, metrics, settings
    public var id: String { rawValue }
    var title: String {
        switch self { case .today: "Hoje"; case .week: "Semana"; case .areas: "Papéis"; case .habits: "Hábitos"; case .agents: "Agentes"; case .metrics: "Métricas"; case .settings: "Ajustes" }
    }
    var icon: String {
        switch self { case .today: "sun.max"; case .week: "tree"; case .areas: "person.2"; case .habits: "leaf"; case .agents: "cpu"; case .metrics: "chart.bar"; case .settings: "gearshape" }
    }
}

/// Raiz compartilhada: barra lateral no Mac, abas no iPhone.
public struct RoutimeRoot: View {
    @State private var store: RoutimeStore
    @State private var selection: AppSection? = .today

    public init(store: RoutimeStore) { _store = State(initialValue: store) }

    public var body: some View {
        Group {
            #if os(macOS)
            NavigationSplitView {
                List(AppSection.allCases, selection: $selection) { s in
                    Label(s.title, systemImage: s.icon).tag(s)
                }
                .navigationSplitViewColumnWidth(min: 160, ideal: 180)
            } detail: {
                detail(selection ?? .today)
            }
            #else
            TabView {
                ForEach(AppSection.allCases) { s in
                    NavigationStack { detail(s) }
                        .tabItem { Label(s.title, systemImage: s.icon) }
                }
            }
            #endif
        }
        .environment(store)
        .tint(.blue)
        .sheet(isPresented: Binding(get: { store.needsEntry }, set: { _ in })) { EntryView().environment(store).interactiveDismissDisabled() }
    }

    @ViewBuilder private func detail(_ s: AppSection) -> some View {
        switch s {
        case .today: TodayView()
        case .week: WeekTreeView()
        case .areas: AreasView()
        case .habits: HabitsView()
        case .agents: AgentsView()
        case .metrics: MetricsView()
        case .settings: SettingsView()
        }
    }
}
