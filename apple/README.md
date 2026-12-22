# Routime — apps Apple (Mac e iPhone)

SwiftUI compartilhado em `RoutimeKit` (modelos, cliente da API v1, estado, telas). `App/Shared` é só o ponto de entrada.

- Compilar e testar o pacote: `cd apple && swift build && swift test` (macOS).
- Gerar o projeto Xcode: `brew install xcodegen && cd apple && xcodegen` → `Routime.xcodeproj` (alvos Routime-macOS e Routime-iOS).
- Sem servidor configurado o app roda em modo demonstração. Em Ajustes: endereço do servidor e token (ou e-mail/senha → `POST /api/auth/token`).
- Contrato da API: `docs/api.md` do servidor.

## Pendente com o dono (não dá para fazer de fora)
- Assinatura: escolher o Team da conta Apple em cada alvo (Signing & Capabilities) e rodar no iPhone/Mac.
- Instalar no iPhone (cabo ou TestFlight) e confiar no perfil de desenvolvedor.
- Widgets, Island/Live Activities e notificações exigem capabilities na conta Apple — fase seguinte.
