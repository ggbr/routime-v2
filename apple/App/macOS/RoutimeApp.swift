import SwiftUI
import RoutimeKit

@main
struct RoutimeApp: App {
    @State private var store = RoutimeStore()

    var body: some Scene {
        WindowGroup {
            RoutimeRoot(store: store).frame(minWidth: 760, minHeight: 520)
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        MenuBarExtra("Routime", systemImage: "leaf") {
            MenuBarContent().environment(store)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Item na barra de menus: o que vem a seguir e quanto saldo resta.
struct MenuBarContent: View {
    @Environment(RoutimeStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Hoje").font(.headline)
            Label("\(Dates.hm(store.day.balance.free)) livres", systemImage: "hourglass")
            Divider()
            ForEach(store.myTasks.filter { !$0.isDone }.prefix(4)) { task in
                Button { Task { await store.toggle(task) } } label: {
                    Label(task.title, systemImage: "circle")
                }.buttonStyle(.plain)
            }
            let waiting = store.agentTasks(in: .verify).count
            if waiting > 0 { Label("\(waiting) para verificar", systemImage: "eye").foregroundStyle(.orange) }
            Divider()
            Button("Atualizar") { Task { await store.refresh() } }
            Button("Sair do Routime") { NSApplication.shared.terminate(nil) }
        }
        .padding(12)
        .frame(width: 280)
        .task { await store.refresh() }
    }
}
