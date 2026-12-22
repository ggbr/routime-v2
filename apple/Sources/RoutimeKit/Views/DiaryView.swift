import SwiftUI

/// Diário em blocos, amarrado ao dia. Centro da tela Hoje.
struct DiaryView: View {
    @Environment(RoutimeStore.self) private var store

    var body: some View {
        @Bindable var store = store
        ZStack(alignment: .topLeading) {
            RuledPaper()
            VStack(alignment: .leading, spacing: 2) {
                ForEach($store.diary) { $block in
                    DiaryBlockRow(block: $block)
                        .contextMenu { Button("Apagar bloco", systemImage: "trash", role: .destructive) { Task { await store.deleteDiaryBlock(block) } } }
                }
                Menu {
                    ForEach([DiaryBlockType.text, .heading, .todo, .quote], id: \.self) { t in
                        Button(label(t), systemImage: icon(t)) { Task { await store.addDiaryBlock(t) } }
                    }
                } label: { Label("Adicionar bloco", systemImage: "plus") }
                .fixedSize()
                .padding(.top, 8)
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            switch block.type {
            case .todo, .task:
                Button { block.checked = !(block.checked ?? false); Task { await store.saveDiaryBlock(block) } } label: {
                    Image(systemName: (block.checked ?? false) ? "checkmark.square.fill" : "square")
                }.buttonStyle(.plain)
            case .quote:
                Rectangle().fill(Color.accentColor).frame(width: 3)
            default: EmptyView()
            }
            TextField("Escreva…", text: Binding(get: { block.content ?? "" }, set: { block.content = $0 }), axis: .vertical)
                .textFieldStyle(.plain)
                .font(font)
                .italic(block.type == .quote)
                .onSubmit { Task { await store.saveDiaryBlock(block) } }
        }
        .padding(.vertical, 2)
    }

    private var font: Font {
        block.type == .heading ? .title2.weight(.semibold) : .body
    }
}
