import SwiftUI

/// Entrada: endereço do servidor, e-mail e senha; ou seguir em modo demonstração.
struct EntryView: View {
    @Environment(RoutimeStore.self) private var store
    @State private var email = ""
    @State private var password = ""
    @State private var message: String?
    @State private var busy = false

    var body: some View {
        @Bindable var store = store
        VStack(spacing: 18) {
            Image(systemName: "leaf.fill").font(.system(size: 44)).foregroundStyle(.green)
            Text("Routime").font(.largeTitle.weight(.semibold))
            Text("Cuide da árvore, não do fruto.").foregroundStyle(.secondary)
            VStack(spacing: 10) {
                TextField("Endereço do servidor (https://…)", text: $store.serverURL).autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never).keyboardType(.URL)
                    #endif
                TextField("E-mail", text: $email).autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never).keyboardType(.emailAddress)
                    #endif
                SecureField("Senha", text: $password)
            }
            .textFieldStyle(.roundedBorder)
            Button { Task { await login() } } label: { Text(busy ? "Entrando…" : "Entrar").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent).controlSize(.large)
                .disabled(busy || email.isEmpty || password.isEmpty || URL(string: store.serverURL)?.host == nil)
                .keyboardShortcut(.defaultAction)
            if let message { Text(message).font(.footnote).foregroundStyle(.red) }
            Button("Explorar em modo demonstração") { store.demoChosen = true }.buttonStyle(.plain).foregroundStyle(.secondary)
        }
        .padding(28)
        .frame(maxWidth: 420)
        .frame(minWidth: 380, minHeight: 460)
    }

    private func login() async {
        guard let url = URL(string: store.serverURL) else { return }
        busy = true; defer { busy = false }
        do {
            #if os(macOS)
            let device = "Routime Mac"
            #else
            let device = "Routime iPhone"
            #endif
            store.token = try await APIClient.login(baseURL: url, email: email, password: password, device: device)
            password = ""
            await store.refresh()
        } catch { message = error.localizedDescription }
    }
}

/// Imprevisto: mostra o que pode ceder (do menor peso ao maior) e só remarca depois de confirmar.
struct DisruptionSheet: View {
    @Environment(RoutimeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var areaId = 0
    @State private var minutes = 30
    @State private var weight = Weight.high
    @State private var urgency = Urgency.now
    @State private var preview: APIClient.DisruptionPreview?
    @State private var chosen: Set<String> = []

    private var request: APIClient.Disruption {
        let picked = preview?.candidates.filter { chosen.contains($0.id) }.map(\.asYield)
        return .init(title: title, lifeAreaId: areaId, minutes: minutes, urgency: urgency, weight: weight, yield: picked)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("O que chegou?", text: $title)
                Picker("Área da vida", selection: $areaId) {
                    ForEach(store.areas.filter { $0.archived != true }) { Text($0.name).tag($0.id) }
                }
                Stepper("Duração: \(Dates.hm(minutes))", value: $minutes, in: 5...600, step: 5)
                Picker("Peso", selection: $weight) { ForEach(Weight.allCases, id: \.self) { Text($0.title).tag($0) } }
                Button("Ver o que pode ceder") { Task { preview = await store.previewDisruption(request); chosen = [] } }
                    .disabled(title.isEmpty)
                if let preview {
                    Section(preview.overflowMinutes > 0 ? "Faltam \(Dates.hm(preview.overflowMinutes)). Escolha o que cede:" : "Cabe no saldo (\(Dates.hm(preview.freeBefore)) livres).") {
                        ForEach(preview.candidates) { c in
                            Toggle(isOn: Binding(get: { chosen.contains(c.id) }, set: { on in
                                if on { chosen.insert(c.id) } else { chosen.remove(c.id) } })) {
                                VStack(alignment: .leading) {
                                    Text(c.title)
                                    Text("\(c.weight?.title ?? "") · \(Dates.hm(c.minutes))").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Imprevisto")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Encaixar") { Task { await store.confirmDisruption(request); dismiss() } }
                        .disabled(preview == nil)
                }
            }
        }
        .frame(minWidth: 440, minHeight: 440)
        .onAppear { if areaId == 0 { areaId = store.areas.first { $0.slug != "sono" }?.id ?? 0 } }
    }
}
