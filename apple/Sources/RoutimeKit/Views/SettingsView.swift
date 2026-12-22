import SwiftUI

struct SettingsView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var email = ""
    @State private var password = ""
    @State private var message: String?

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
            Section {
                Button("Testar conexão") { Task { await store.refresh(); message = store.error ?? "Conectado." } }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Ajustes")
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
