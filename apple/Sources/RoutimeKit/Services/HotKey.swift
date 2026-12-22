#if os(macOS)
import AppKit
import Carbon.HIToolbox

/// Atalho global de captura rápida. O padrão evita o ⌃Espaço do macOS (trocar fonte de entrada); dá para trocar nos Ajustes.
public enum HotKeyChoice: String, CaseIterable, Identifiable, Sendable {
    case ctrlOpt, optShift, ctrlShift
    public var id: String { rawValue }
    public var title: String { switch self { case .ctrlOpt: "⌃⌥Espaço"; case .optShift: "⌥⇧Espaço"; case .ctrlShift: "⌃⇧Espaço" } }
    var modifiers: UInt32 {
        switch self {
        case .ctrlOpt: UInt32(controlKey | optionKey)
        case .optShift: UInt32(optionKey | shiftKey)
        case .ctrlShift: UInt32(controlKey | shiftKey)
        }
    }
    public static var saved: HotKeyChoice { HotKeyChoice(rawValue: UserDefaults.standard.string(forKey: "hotKey") ?? "") ?? .ctrlOpt }
}

public enum HotKey {
    nonisolated(unsafe) static var handler: (() -> Void)?
    nonisolated(unsafe) private static var ref: EventHotKeyRef?
    nonisolated(unsafe) private static var installed = false

    public static func register(_ choice: HotKeyChoice = .saved, action: (() -> Void)? = nil) {
        if let action { handler = action }
        if !installed {
            installed = true
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
                DispatchQueue.main.async { HotKey.handler?() }
                return noErr
            }, 1, &spec, nil, nil)
        }
        if let ref { UnregisterEventHotKey(ref); self.ref = nil }
        let id = EventHotKeyID(signature: OSType(0x52544D45), id: 1)
        RegisterEventHotKey(UInt32(kVK_Space), choice.modifiers, id, GetApplicationEventTarget(), 0, &ref)
        UserDefaults.standard.set(choice.rawValue, forKey: "hotKey")
    }
}
#endif
