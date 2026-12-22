import SwiftUI

/// Ajustes. Mac: painéis em abas (Geral, Papéis, Carga e saldo, Hábitos, Agentes, Cofre, Diário, Atalhos). iPhone: lista.
struct SettingsView: View {
    enum Pane: String, CaseIterable, Identifiable {
        case general = "Geral", areas = "Papéis", load = "Carga e saldo", habits = "Hábitos", vault = "Cofre", diary = "Diário", shortcuts = "Atalhos", agents = "Agentes"
        var id: String { rawValue }
    }

    @Environment(RoutimeStore.self) private var store
    @State private var pane = Pane.general
    @State private var email = ""
    @State private var password = ""
    @State private var message: String?
    @State private var agentName = ""
    @State private var newToken: String?
    @State private var newArea = ""
    #if os(macOS)
    @State private var hotKey = HotKeyChoice.saved
    #endif

    static let shortcuts: [(String, String)] = [
        ("Nova tarefa", "⌘N"), ("Captura rápida (qualquer app)", "⌃⌥Espaço, configurável"), ("Imprevisto", "⇧⌘I"),
        ("Ir para hoje", "⌘T"), ("Buscar ou comandar", "⌘K"), ("Verificar entregas", "⇧⌘V"),
        ("Fechar o dia", "⇧⌘E"), ("Atualizar", "⌘R"), ("Atalhos de À mão", "⌥1 a ⌥9"),
    ]

    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                ModePicker(options: Pane.allCases, title: { $0.rawValue }, selection: $pane).padding(10)
            }
            Form { sections(for: pane) }.formStyle(.grouped).textCase(nil)
        }
        .background(Color.windowBackground)
        .navigationTitle("Ajustes")
        .task { await store.loadAgents(); await store.loadVault() }
        #else
        Form { sections(for: nil) }
            .formStyle(.grouped).textCase(nil)
            .navigationTitle("Ajustes")
            .task { await store.loadAgents() }
        #endif
    }

    @ViewBuilder private func sections(for pane: Pane?) -> some View {
        if pane == nil || pane == .general { general }
        if pane == nil || pane == .areas { areasPane }
        if pane == nil || pane == .load { load }
        if pane == nil || pane == .habits { habitsPane }
        if pane == nil || pane == .agents { agentsPane }
        if pane == nil || pane == .vault { vaultPane }
        if pane == nil || pane == .diary { diaryPane }
        if pane == nil || pane == .shortcuts { shortcutsPane }
    }

    // MARK: Painéis

    @ViewBuilder private var general: some View {
        @Bindable var store = store
        Section("Aparência") {
            Picker("Tema", selection: $store.appearance) {
                Text("Escuro").tag("dark"); Text("Claro").tag("light"); Text("Igual ao sistema").tag("system")
            }
            .pickerStyle(.segmented)
        }
        Section("Servidor") {
            TextField("Endereço (https://…)", text: $store.serverURL)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never).keyboardType(.URL)
                #endif
            SecureField("Token", text: $store.token)
        }
        Section("Entrar com e-mail e senha") {
            TextField("E-mail", text: $email)
            SecureField("Senha", text: $password)
            Button("Obter token") { Task { await login() } }
                .disabled(email.isEmpty || password.isEmpty || URL(string: store.serverURL)?.host == nil)
            if let message { Text(message).font(.footnote).foregroundStyle(.secondary) }
            Button("Testar conexão") { Task { await store.refresh(); message = store.error ?? "Conectado." } }
        }
        Section("Segurança") {
            Toggle(isOn: $store.biometricLock) { Label("Pedir Touch ID ou Face ID ao abrir", systemImage: "touchid") }
        }
        #if os(macOS)
        Section("Captura rápida") {
            Picker("Atalho global", selection: $hotKey) { ForEach(HotKeyChoice.allCases) { Text($0.title).tag($0) } }
                .onChange(of: hotKey) { _, new in HotKey.register(new) }
        }
        #endif
    }

    @ViewBuilder private var areasPane: some View {
        Section("Papéis") {
            ForEach(store.areas.filter { $0.archived != true }) { a in
                HStack { Circle().fill(Color(hex: a.color)).frame(width: 10, height: 10); Text(a.name) }
            }
        }
        Section("Novo papel") {
            HStack {
                TextField("Nome", text: $newArea)
                Button("Adicionar") {
                    let palette = ["#FF375F", "#00C8D6", "#6D7CFF", "#FF9230", "#30D158", "#BF5AF2", "#FFD60A"]
                    Task { await store.addArea(name: newArea, color: palette[store.areas.count % palette.count]); newArea = "" }
                }.disabled(newArea.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Text("Para renomear, juntar ou arquivar, use a tela Papéis.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var load: some View {
        @Bindable var store = store
        Section("Carga e saldo") {
            Stepper("Sono: \(Dates.hm(store.daySettings.sleepMinutes))", value: $store.daySettings.sleepMinutes, in: 240...720, step: 30)
            Stepper("Limite de trabalho: \(Dates.hm(store.daySettings.workLimitMinutes))", value: $store.daySettings.workLimitMinutes, in: 120...720, step: 30)
            Stepper("Verificação: \(Dates.hm(store.daySettings.verificationMinutes)) por bloco", value: $store.daySettings.verificationMinutes, in: 10...120, step: 5)
            Text("Blocos de verificação: " + store.daySettings.verificationSlots.joined(separator: ", ")).font(.footnote).foregroundStyle(.secondary)
            Button("Salvar carga e saldo") { Task { await store.saveSettings() } }.disabled(store.isDemo)
        }
    }

    @ViewBuilder private var habitsPane: some View {
        Section("Hábitos") {
            ForEach(store.habits) { h in
                HStack { Text(h.name); Spacer(); Text(Dates.hm(h.minutes)).foregroundStyle(.secondary) }
            }
            Text("Criar e editar hábitos: tela Hábitos.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var agentsPane: some View {
        Section("Agentes (API e MCP)") {
            ForEach(store.agents) { a in
                HStack { Label(a.name, systemImage: "cpu"); Spacer()
                    Button("Revogar", role: .destructive) { Task { await store.revokeAgent(a) } }.controlSize(.small) }
            }
            if store.agents.isEmpty { Text("Nenhum agente conectado.").foregroundStyle(.secondary) }
            #if os(macOS)
            HStack {
                TextField("Nome do agente", text: $agentName)
                Button("Criar token") { Task { newToken = await store.createAgent(name: agentName); agentName = "" } }
                    .disabled(agentName.isEmpty || store.isDemo)
            }
            if let newToken { Text("Token (aparece só agora): ").font(.footnote) + Text(newToken).font(.footnote.monospaced()) }
            #else
            Text("Criar token de agente só existe no Mac.").font(.footnote).foregroundStyle(.secondary)
            #endif
            Text("Os blocos de verificação ficam em Carga e saldo.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var vaultPane: some View {
        Section("Cofre") { NavigationLink("Abrir o cofre") { VaultView() } }
    }

    @ViewBuilder private var diaryPane: some View {
        Section("Diário") {
            Text("O diário é salvo no servidor junto com o dia fechado. A busca é por texto.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var shortcutsPane: some View {
        Section("Atalhos de À mão") { NavigationLink("Editar atalhos") { LinksEditor() } }
        Section("Atalhos de teclado") {
            ForEach(Self.shortcuts, id: \.0) { s in HStack { Text(s.0); Spacer(); Text(s.1).foregroundStyle(.secondary).monospaced() } }
        }
    }

    private func login() async {
        guard let url = URL(string: store.serverURL) else { return }
        do {
            #if os(macOS)
            let device = "Routime Mac"
            #else
            let device = "Routime iPhone"
            #endif
            store.token = try await APIClient.login(baseURL: url, email: email, password: password, device: device)
            password = ""
            message = "Token salvo."
            await store.refresh()
        } catch { message = error.localizedDescription }
    }
}
