import Foundation
import LocalAuthentication
import UserNotifications

/// Touch ID / Face ID ao abrir o app.
enum Biometrics {
    static func unlock() async -> Bool {
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else { return true }
        return (try? await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Abrir o Routime")) ?? false
    }
}

/// Avisos locais com ações: lembra dos blocos de verificação nos horários configurados.
@MainActor
public final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    public static let shared = Notifier()
    public var onOpenAgents: (() -> Void)?

    public func setUp() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let open = UNNotificationAction(identifier: "open-agents", title: "Ver entregas", options: [.foreground])
        let later = UNNotificationAction(identifier: "later", title: "Mais tarde", options: [])
        center.setNotificationCategories([UNNotificationCategory(identifier: "verify", actions: [open, later], intentIdentifiers: [], options: [])])
    }

    /// Pede permissão só quando o primeiro foco começa.
    public func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Reagenda um aviso diário em cada horário "HH:MM" de verificação.
    public func scheduleVerification(slots: [String]) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<8).map { "verify-\($0)" })
        for (i, slot) in slots.prefix(8).enumerated() {
            let parts = slot.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { continue }
            let content = UNMutableNotificationContent()
            content.title = "Hora de verificar"
            content.body = "Há entregas dos agentes esperando por você."
            content.categoryIdentifier = "verify"
            content.sound = .default
            var comps = DateComponents(); comps.hour = parts[0]; comps.minute = parts[1]
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            center.add(UNNotificationRequest(identifier: "verify-\(i)", content: content, trigger: trigger))
        }
    }

    nonisolated public func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if response.actionIdentifier == "open-agents" || response.actionIdentifier == UNNotificationDefaultActionIdentifier {
            await MainActor.run { Notifier.shared.onOpenAgents?() }
        }
    }

    nonisolated public func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
