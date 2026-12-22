#if os(macOS)
import XCTest
import SwiftUI
import AppKit
@testable import RoutimeKit

/// Renderiza as telas do Mac direto para PNG (sem captura de tela). Só roda com ROUTIME_SHOTS apontando para uma pasta.
@MainActor
final class RenderTests: XCTestCase {
    func testRenderScreens() throws {
        guard let dir = ProcessInfo.processInfo.environment["ROUTIME_SHOTS"] else { throw XCTSkip("Sem ROUTIME_SHOTS") }
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        _ = NSApplication.shared
        UserDefaults.standard.set(true, forKey: "demoChosen")

        let screens: [(String, AnyView)] = [
            ("today", AnyView(TodayView())),
            ("week", AnyView(WeekHost())),
            ("tree", AnyView(WeekTreeView())),
            ("areas", AnyView(AreasView())),
            ("habits", AnyView(HabitsView())),
            ("diary", AnyView(DiaryTabView())),
            ("agents", AnyView(AgentsView())),
            ("metrics", AnyView(MetricsView())),
            ("settings", AnyView(SettingsView())),
        ]
        for (name, view) in screens {
            for dark in [false, true] {
                let store = RoutimeStore()
                let root = NavigationStack { view }
                    .environment(store)
                    .environment(\.locale, Locale(identifier: "pt_BR"))
                    .preferredColorScheme(dark ? .dark : .light)
                    .frame(width: 1200, height: 800)
                let host = NSHostingView(rootView: root)
                host.frame = NSRect(x: 0, y: 0, width: 1200, height: 800)
                let window = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
                window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                window.contentView = host
                host.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date().addingTimeInterval(0.6))
                host.layoutSubtreeIfNeeded()
                guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { continue }
                host.cacheDisplay(in: host.bounds, to: rep)
                if let png = rep.representation(using: .png, properties: [:]) {
                    try png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("mac-\(name)-\(dark ? "escuro" : "claro").png"))
                }
            }
        }
    }
}
#endif
