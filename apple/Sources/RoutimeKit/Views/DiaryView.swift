import SwiftUI

/// Diário em blocos, amarrado ao dia. Centro da tela Hoje: data como título, hora na margem, pauta de 30 pt.
struct DiaryView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var draft = ""
    private let line: CGFloat = 30
    private let gutter: CGFloat = 76

    private var title: Text {
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = "EEEE, d 'de' MMMM"
        let d = DateFormatter(); d.dateFormat = "yyyy-MM-dd"
        let t = d.date(from: store.diaryDate).map(f.string) ?? store.diaryDate
        return Text(t.prefix(1).uppercased() + t.dropFirst())
    }

    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                title.font(.title3.weight(.semibold))
                Spacer()
                Button { Task { await store.shiftDiary(-1) } } label: { Image(systemName: "chevron.left") }
                Button { Task { await store.shiftDiary(1) } } label: { Image(systemName: "chevron.right") }
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 8)

            ScrollView {
                ZStack(alignment: .topLeading) {
                    RuledPaper(spacing: line)
                    Rectangle().fill(Color.red.opacity(0.10)).frame(width: 1).padding(.leading, gutter)
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach($store.diary) { $block in
                            DiaryBlockRow(block: $block, time: store.diaryTime(block), gutter: gutter, line: line)
                                .contextMenu { Button("Apagar bloco", systemImage: "trash", role: .destructive) { Task { await store.deleteDiaryBlock(block) } } }
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Color.clear.frame(width: gutter)
                            TextField("Digite / para inserir um bloco", text: $draft)
                                .textFieldStyle(.plain).font(.system(size: 15))
                                .padding(.leading, 12)
                                .frame(minHeight: line)
                                .onSubmit { commit() }
                            Menu {
                                ForEach([DiaryBlockType.text, .heading, .todo, .quote], id: \.self) { t in
                                    Button(label(t), systemImage: icon(t)) { Task { await store.addDiaryBlock(t) } }
                                }
                            } label: { Image(systemName: "plus") }
                            .fixedSize().padding(.trailing, 12)
                        }
                    }
                    .padding(.top, 2)
                }
            }
            HStack {
                Text("Salvo agora").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("\(store.diary.count) blocos").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// "/titulo", "/tarefa" e "/citacao" escolhem o tipo do bloco; o resto vira texto.
    private func commit() {
        var text = draft.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        var type = DiaryBlockType.text
        let map: [(String, DiaryBlockType)] = [("/titulo ", .heading), ("/tarefa ", .todo), ("/citacao ", .quote)]
        for (prefix, t) in map where text.lowercased().hasPrefix(prefix) { type = t; text = String(text.dropFirst(prefix.count)) }
        draft = ""
        Task { await store.addDiaryBlock(type, content: text) }
    }

    private func label(_ t: DiaryBlockType) -> String {
        switch t { case .text: "Texto"; case .heading: "Título"; case .todo: "Tarefa"; case .quote: "Citação"; case .task: "Tarefa do dia" }
    }
    private func icon(_ t: DiaryBlockType) -> String {
        switch t { case .text: "text.alignleft"; case .heading: "textformat.size"; case .todo: "checkmark.square"; case .quote: "text.quote"; case .task: "checklist" }
    }
}

struct DiaryBlockRow: View {
    @Environment(RoutimeStore.self) private var store
    @Binding var block: DiaryBlock
    var time: String?
    var gutter: CGFloat
    var line: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(time ?? "").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                .frame(width: gutter - 12, alignment: .trailing).padding(.trailing, 12)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                switch block.type {
                case .todo:
                    Button { block.checked = !(block.checked ?? false); Task { await store.saveDiaryBlock(block) } } label: {
                        Image(systemName: (block.checked ?? false) ? "checkmark.square.fill" : "square")
                    }.buttonStyle(.plain)
                case .task:
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                case .quote:
                    Rectangle().fill(Color.accentColor).frame(width: 3, height: line - 8)
                default: EmptyView()
                }
                TextField("Escreva…", text: Binding(get: { block.content ?? "" }, set: { block.content = $0 }), axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(block.type == .heading ? .system(size: 17, weight: .semibold) : .system(size: 15))
                    .foregroundStyle(block.type == .task ? Color.secondary : Color.primary)
                    .italic(block.type == .quote)
                    .onSubmit { Task { await store.saveDiaryBlock(block) } }
            }
            .padding(.trailing, 12)
        }
        .frame(minHeight: line, alignment: .topLeading)
    }
}
