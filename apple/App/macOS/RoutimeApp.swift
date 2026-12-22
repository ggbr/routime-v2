import SwiftUI
import Carbon.HIToolbox
import RoutimeKit

@main
struct RoutimeApp: App {
    @State private var store = RoutimeStore()

    var body: some Scene {
        WindowGroup {
            RoutimeRoot(store: store)
                .frame(minWidth: 760, minHeight: 520)
                .onAppear { HotKey.register { store.showQuickCapture = true; NSApp.activate(ignoringOtherApps: true) } }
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
            MenuBarContent().environment(store)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Folha de captura rápida (⌃Espaço).
struct QuickCapturePanel: View {
    var store: RoutimeStore
    var body: some View {
        QuickCaptureView { store.showQuickCapture = false }.environment(store)
    }
}

/// Atalho global ⌃Espaço, mesmo com outro app em primeiro plano.
enum HotKey {
    nonisolated(unsafe) static var handler: (() -> Void)?
    nonisolated(unsafe) private static var ref: EventHotKeyRef?

    static func register(_ action: @escaping () -> Void) {
        guard ref == nil else { return }
        handler = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { HotKey.handler?() }
            return noErr
        }, 1, &spec, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x52544D45), id: 1)
        RegisterEventHotKey(UInt32(kVK_Space), UInt32(controlKey), id, GetApplicationEventTarget(), 0, &ref)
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
