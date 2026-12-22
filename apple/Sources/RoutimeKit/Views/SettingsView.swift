import SwiftUI

struct SettingsView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var email = ""
    @State private var password = ""
    @State private var message: String?
    @State private var agentName = ""
    #if os(macOS)
    @State private var hotKey = HotKeyChoice.saved
    #endif
    @State private var newToken: String?

    static let shortcuts: [(String, String)] = [
        ("Nova tarefa", "⌘N"), ("Captura rápida (qualquer app)", "⌃⌥Espaço, configurável"), ("Imprevisto", "⇧⌘I"),
        ("Ir para hoje", "⌘T"), ("Buscar ou comandar", "⌘K"), ("Verificar entregas", "⇧⌘V"),
        ("Fechar o dia", "⇧⌘E"), ("Atualizar", "⌘R"),
    ]

    var body: some View {
        @Bindable var store = store
        Form {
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
            }
            Section("Carga e saldo") {
                Stepper("Sono: \(Dates.hm(store.daySettings.sleepMinutes))", value: $store.daySettings.sleepMinutes, in: 240...720, step: 30)
                Stepper("Limite de trabalho: \(Dates.hm(store.daySettings.workLimitMinutes))", value: $store.daySettings.workLimitMinutes, in: 120...720, step: 30)
                Stepper("Verificação: \(Dates.hm(store.daySettings.verificationMinutes)) por bloco", value: $store.daySettings.verificationMinutes, in: 10...120, step: 5)
                Text("Blocos de verificação: " + store.daySettings.verificationSlots.joined(separator: ", ")).font(.footnote).foregroundStyle(.secondary)
                Button("Salvar carga e saldo") { Task { await store.saveSettings() } }.disabled(store.isDemo)
            }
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
                if let newToken {
                    Text("Token (aparece só agora): ").font(.footnote) + Text(newToken).font(.footnote.monospaced())
                }
                #else
                Text("Criar token de agente só existe no Mac.").font(.footnote).foregroundStyle(.secondary)
                #endif
                Text("Blocos de verificação e permissões: veja Carga e saldo.").font(.footnote).foregroundStyle(.secondary)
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
            Section("Mais") {
                NavigationLink("Atalhos de À mão") { LinksEditor() }
                NavigationLink("Cofre") { VaultView() }
            }
            #if os(macOS)
            Section("Atalhos de teclado") {
                ForEach(Self.shortcuts, id: \.0) { s in HStack { Text(s.0); Spacer(); Text(s.1).foregroundStyle(.secondary).monospaced() } }
            }
            #endif
            Section {
                Button("Testar conexão") { Task { await store.refresh(); message = store.error ?? "Conectado." } }
            }
        }
        .formStyle(.grouped)
        .textCase(nil)
        .navigationTitle("Ajustes")
        .task { await store.loadAgents() }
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
