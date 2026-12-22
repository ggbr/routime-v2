import SwiftUI

/// Diário: busca por texto e página do dia. (Busca por sentido ainda não existe no servidor.)
struct DiaryTabView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var query = ""

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Buscar no diário", text: $query)
                    .textFieldStyle(.plain)
                    .onSubmit { Task { await store.searchDiary(query) } }
                    .onChange(of: query) { _, new in if new.isEmpty { store.searchHits = [] } }
            }
            .padding(10)
            .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            if !query.isEmpty {
                if store.searchHits.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    List(store.searchHits) { hit in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(hit.date).font(.caption).foregroundStyle(.secondary)
                            Text(hit.snippet)
                        }
                    }
                }
            } else {
                DiaryView()
            }
        }
        .padding(16)
        .background(Color.windowBackground)
        .navigationTitle("Diário")
        .task { await store.refresh() }
    }
}

/// Buscar ou comandar (⌘K): ir para uma tela ou concluir uma tarefa.
struct CommandPalette: View {
    @Environment(RoutimeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        VStack(spacing: 0) {
            TextField("Buscar ou comandar…", text: $query).textFieldStyle(.roundedBorder).padding()
            List {
                ForEach(AppSection.allCases.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }) { s in
                    Button { store.section = s; dismiss() } label: { Label("Ir para \(s.title)", systemImage: s.icon) }
                }
                ForEach(store.myTasks.filter { !$0.isDone && (query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)) }) { t in
                    Button { Task { await store.toggle(t); dismiss() } } label: { Label("Concluir: \(t.title)", systemImage: "checkmark.circle") }
                }
            }
        }
        .frame(minWidth: 420, minHeight: 360)
    }
}

/// Captura rápida: uma linha que vira tarefa de hoje no primeiro papel.
struct QuickCaptureView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var text = ""
    var onDone: () -> Void = {}

    var body: some View {
        HStack {
            Image(systemName: "plus.circle.fill").foregroundStyle(.tint)
            TextField("Captura rápida", text: $text)
                .textFieldStyle(.plain).font(.title3)
                .onSubmit {
                    let t = text.trimmingCharacters(in: .whitespaces)
                    guard !t.isEmpty else { return }
                    let area = store.areas.first { $0.slug != "sono" && $0.archived != true }?.id ?? 0
                    Task { await store.addTask(title: t, areaId: area, minutes: 30, weight: .medium, urgency: .today); text = ""; onDone() }
                }
        }
        .padding(16)
        .frame(width: 460)
    }
}
