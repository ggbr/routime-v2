import SwiftUI

/// Cofre: lista sem segredo; revelar só ao pedir.
struct VaultView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var revealed: [Int: String] = [:]

    var body: some View {
        List {
            if store.vault.isEmpty { Text(store.isDemo ? "Conecte o servidor para ver o cofre." : "Cofre vazio.").foregroundStyle(.secondary) }
            ForEach(store.vault) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.headline)
                    if let u = item.username { Text(u).foregroundStyle(.secondary) }
                    HStack {
                        Text(revealed[item.id] ?? "••••••••").monospaced()
                        Spacer()
                        Button(revealed[item.id] == nil ? "Mostrar" : "Esconder") {
                            if revealed[item.id] != nil { revealed[item.id] = nil } else {
                                Task { revealed[item.id] = await store.reveal(item) }
                            }
                        }
                        if let s = revealed[item.id] {
                            Button("Copiar") { copy(s) }
                        }
                    }.controlSize(.small)
                }
            }
        }
        .navigationTitle("Cofre")
        .task { await store.loadVault() }
    }

    private func copy(_ s: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string)
        #else
        UIPasteboard.general.string = s
        #endif
    }
}

struct LinksEditor: View {
    @Environment(RoutimeStore.self) private var store
    @State private var title = ""
    @State private var url = ""

    var body: some View {
        Form {
            Section("Atalhos de À mão") {
                ForEach(store.links) { l in
                    HStack { Text(l.title); Spacer(); Text(l.url).foregroundStyle(.secondary).lineLimit(1)
                        Button(role: .destructive) { Task { await store.deleteLink(l) } } label: { Image(systemName: "trash") }.buttonStyle(.borderless) }
                }
            }
            Section("Novo atalho") {
                TextField("Título", text: $title)
                TextField("Endereço (https://…)", text: $url)
                Button("Adicionar") { Task { await store.addLink(title: title, url: url); title = ""; url = "" } }
                    .disabled(title.isEmpty || URL(string: url)?.host == nil)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Atalhos")
    }
}
