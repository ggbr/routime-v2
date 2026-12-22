import SwiftUI
#if os(iOS)
import MediaPlayer
#endif

/// Música na mesa: controla o app Música (Mac: via AppleScript; iPhone: player do sistema).
struct MusicCard: View {
    @State private var title = "Nada tocando"
    @State private var playing = false
    private let poll = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note").foregroundStyle(.secondary)
            Text(title).lineLimit(1).font(.callout)
            Spacer()
            Button { send(.previous) } label: { Image(systemName: "backward.fill") }
            Button { send(.playPause) } label: { Image(systemName: playing ? "pause.fill" : "play.fill") }
            Button { send(.next) } label: { Image(systemName: "forward.fill") }
        }
        .buttonStyle(.borderless)
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onAppear { refresh() }
        .onReceive(poll) { _ in refresh() }
    }

    enum Command { case previous, playPause, next }

    #if os(macOS)
    private func script(_ source: String) -> String? {
        var err: NSDictionary?
        return NSAppleScript(source: source)?.executeAndReturnError(&err).stringValue
    }

    private func send(_ c: Command) {
        let verb = switch c { case .previous: "previous track"; case .playPause: "playpause"; case .next: "next track" }
        Task.detached { _ = script("tell application \"Music\" to \(verb)") ; await MainActor.run { refresh() } }
    }

    private func refresh() {
        Task.detached {
            let out = script("""
            if application "Music" is running then
              tell application "Music"
                if player state is playing then
                  return "1|" & (name of current track) & " · " & (artist of current track)
                else
                  return "0|Pausado"
                end if
              end tell
            else
              return "0|Música fechada"
            end if
            """) ?? "0|Nada tocando"
            let parts = out.split(separator: "|", maxSplits: 1).map(String.init)
            await MainActor.run { playing = parts.first == "1"; title = parts.count > 1 ? parts[1] : "Nada tocando" }
        }
    }
    #else
    private var player: MPMusicPlayerController { .systemMusicPlayer }

    private func send(_ c: Command) {
        switch c {
        case .previous: player.skipToPreviousItem()
        case .next: player.skipToNextItem()
        case .playPause: if player.playbackState == .playing { player.pause() } else { player.play() }
        }
        refresh()
    }

    private func refresh() {
        playing = player.playbackState == .playing
        if let item = player.nowPlayingItem { title = [item.title, item.artist].compactMap { $0 }.joined(separator: " · ") }
        else { title = "Nada tocando" }
    }
    #endif
}
