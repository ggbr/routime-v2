import SwiftUI
import RoutimeKit

@main
struct RoutimeApp: App {
    @State private var store = RoutimeStore()

    var body: some Scene {
        WindowGroup {
            RoutimeRoot(store: store)
                .frame(minWidth: 760, minHeight: 520)
                .onAppear { HotKey.register(action: { store.showQuickCapture = true; NSApp.activate(ignoringOtherApps: true) }) }
                .sheet(isPresented: Bindable(store).showQuickCapture) {
                    QuickCapturePanel(store: store)
                }
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Ir") {
                Button("Hoje") { store.section = .today }.keyboardShortcut("t")
                Button("Buscar ou comandar") { store.showPalette = true }.keyboardShortcut("k")
                Button("Verificar entregas") { store.section = .agents }.keyboardShortcut("v", modifiers: [.command, .shift])
                Button("Saldo e semana") { store.section = .week }.keyboardShortcut("b")
            }
        }

        MenuBarExtra("Routime", systemImage: "leaf") {
            MenuBarContent().environment(store).preferredColorScheme(store.colorScheme)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Folha de captura rápida (atalho global, configurável em Ajustes).
struct QuickCapturePanel: View {
    var store: RoutimeStore
    var body: some View {
        QuickCaptureView { store.showQuickCapture = false }.environment(store)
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
            Button("Nova tarefa") { store.showQuickCapture = true; NSApplication.shared.activate(ignoringOtherApps: true) }
            Button("Atualizar") { Task { await store.refresh() } }
            Button("Sair do Routime") { NSApplication.shared.terminate(nil) }
        }
        .padding(12)
        .frame(width: 280)
        .task { await store.refresh() }
    }
}
