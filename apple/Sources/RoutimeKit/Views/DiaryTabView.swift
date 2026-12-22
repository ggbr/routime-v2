import SwiftUI

/// Diário: coluna de dias salvos com busca (trecho destacado) e a página do dia ao lado.
struct DiaryTabView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var query = ""

    var body: some View {
        #if os(macOS)
        HStack(spacing: 12) {
            VStack(spacing: 10) { searchField; daysList }.frame(width: 300)
            DiaryView()
        }
        .padding(16)
        .background(Color.windowBackground)
        .navigationTitle("Diário")
        .task { await store.refresh() }
        #else
        VStack(spacing: 10) {
            searchField
            if query.isEmpty { DiaryView() } else { daysList }
        }
        .padding(16)
        .background(Color.windowBackground)
        .navigationTitle("Diário")
        .task { await store.refresh() }
        #endif
    }

    private var searchField: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Buscar no diário", text: $query)
                .textFieldStyle(.plain)
                .onSubmit { Task { await store.searchDiary(query) } }
                .onChange(of: query) { _, new in if new.isEmpty { store.searchHits = [] } }
        }
        .padding(10)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder private var daysList: some View {
        if !query.isEmpty {
            if store.searchHits.isEmpty { ContentUnavailableView.search(text: query) }
            else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(store.searchHits) { hit in
                            Button { open(hit.date) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Self.pretty(hit.date)).font(.caption).foregroundStyle(.secondary)
                                    Text(Self.highlight(hit.snippet, query)).lineLimit(3)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading).padding(10)
                                .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
        } else {
            ScrollView {
                VStack(spacing: 8) {
                    dayRow(date: store.today, words: "Hoje", done: store.myTasks.filter(\.isDone).count)
                    ForEach(store.closures) { c in
                        dayRow(date: c.date, words: c.firstWords ?? "", done: (c.doneByMe ?? 0) + (c.doneByAgent ?? 0))
                    }
                }
            }
        }
    }

    private func dayRow(date: String, words: String, done: Int) -> some View {
        Button { open(date) } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack { Text(Self.pretty(date)).font(.callout.weight(.semibold)); Spacer()
                    Text("\(done) feitas").font(.caption).foregroundStyle(.secondary) }
                Text(words).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(10)
            .background(date == store.diaryDate ? Color.accentColor.opacity(0.12) : Color.cardBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }.buttonStyle(.plain)
    }

    private func open(_ date: String) {
        Task {
            let delta = Dates.days(from: store.diaryDate, to: date)
            if delta != 0 { await store.shiftDiary(delta) }
            query = ""
        }
    }

    static func pretty(_ date: String) -> String {
        let d = DateFormatter(); d.dateFormat = "yyyy-MM-dd"
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = "EEE, d 'de' MMM"
        let t = d.date(from: date).map(f.string) ?? date
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    static func highlight(_ text: String, _ q: String) -> AttributedString {
        var a = AttributedString(text)
        if let r = a.range(of: q, options: .caseInsensitive) { a[r].backgroundColor = .yellow.opacity(0.4) }
        return a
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
