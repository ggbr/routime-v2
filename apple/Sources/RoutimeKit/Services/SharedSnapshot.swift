import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Resumo do dia compartilhado com widgets e barra de menus via App Group.
public struct SharedSnapshot: Codable, Sendable, Equatable {
    public var freeMinutes: Int
    public var nextTasks: [String]
    public var verifyCount: Int
    public var updatedAt: Date

    public static let groupID = "group.br.routime"
    static let key = "snapshot"

    public init(freeMinutes: Int, nextTasks: [String], verifyCount: Int, updatedAt: Date = .now) {
        self.freeMinutes = freeMinutes; self.nextTasks = nextTasks; self.verifyCount = verifyCount; self.updatedAt = updatedAt
    }

    public static let placeholder = SharedSnapshot(freeMinutes: 765, nextTasks: ["Revisar PR do módulo de turmas", "Responder urgência do cliente"], verifyCount: 1)

    static var defaults: UserDefaults { UserDefaults(suiteName: groupID) ?? .standard }

    public static func load() -> SharedSnapshot {
        guard let data = defaults.data(forKey: key), let s = try? JSONDecoder().decode(SharedSnapshot.self, from: data) else { return placeholder }
        return s
    }

    public func save() {
        if let data = try? JSONEncoder().encode(self) { Self.defaults.set(data, forKey: Self.key) }
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}

#if os(iOS)
import ActivityKit

/// Atividade ao vivo do foco (Ilha Dinâmica e tela bloqueada).
public struct FocusAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var endsAt: Date
        public init(endsAt: Date) { self.endsAt = endsAt }
    }
    public var title: String
    public init(title: String) { self.title = title }
}
#endif
