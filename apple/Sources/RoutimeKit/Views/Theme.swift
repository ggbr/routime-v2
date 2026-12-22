import SwiftUI

extension Color {
    public init(hex: String) {
        var s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        self.init(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255, opacity: 1)
    }

    static func adaptive(light: Color, dark: Color) -> Color {
        #if os(macOS)
        Color(nsColor: NSColor(name: nil) { ap in ap.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(dark) : NSColor(light) })
        #else
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
        #endif
    }

    /// Janela: cinza do sistema no claro, #1E1E20 no escuro.
    static var windowBackground: Color {
        #if os(macOS)
        adaptive(light: Color(nsColor: .windowBackgroundColor), dark: Color(hex: "#1E1E20"))
        #else
        adaptive(light: Color(uiColor: .systemGroupedBackground), dark: Color(hex: "#1E1E20"))
        #endif
    }

    /// Cartão: branco opaco no claro; no escuro, branco a 5% sobre a janela (mais claro que o fundo).
    static var cardBackground: Color {
        adaptive(light: .white, dark: Color(hex: "#2A2A2D"))
    }
}

struct Card<Content: View>: View {
    var title: String?
    var systemImage: String?
    var tint: Color?
    @ViewBuilder var content: Content

    init(_ title: String? = nil, systemImage: String? = nil, tint: Color? = nil, @ViewBuilder content: () -> Content) {
        self.title = title; self.systemImage = systemImage; self.tint = tint; self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                HStack(spacing: 6) {
                    if let systemImage { Image(systemName: systemImage).foregroundStyle(tint ?? .secondary) }
                    Text(title).foregroundStyle(.secondary)
                }
                .font(.subheadline.weight(.semibold))
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct AreaDot: View {
    var area: LifeArea?
    var body: some View {
        Circle().fill(Color(hex: area?.color ?? "#8E8E93")).frame(width: 9, height: 9)
    }
}

/// Fundo de caderno com linhas, inspirado no sistema web de referência.
struct RuledPaper: View {
    var spacing: CGFloat = 30
    var body: some View {
        Canvas { ctx, size in
            var y = spacing
            while y < size.height {
                var p = Path(); p.move(to: .init(x: 0, y: y)); p.addLine(to: .init(x: size.width, y: y))
                ctx.stroke(p, with: .color(.secondary.opacity(0.12)), lineWidth: 1)
                y += spacing
            }
        }
        .allowsHitTesting(false)
    }
}

/// Seletor de modos em cápsula (legível no claro e no escuro).
struct ModePicker<T: Hashable & Identifiable>: View {
    var options: [T]
    var title: (T) -> String
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options) { o in
                Button { selection = o } label: {
                    Text(title(o)).font(.callout.weight(.medium))
                        .padding(.horizontal, 14).padding(.vertical, 5)
                        .background(selection == o ? Color.accentColor : Color.clear, in: Capsule())
                        .foregroundStyle(selection == o ? Color.white : Color.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Color.gray.opacity(0.22), in: Capsule())
    }
}

/// Botão em cápsula: azul quando é a ação principal.
struct CapsuleButtonStyle: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .padding(.horizontal, 14).padding(.vertical, 5)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .background(prominent ? Color.accentColor : Color.gray.opacity(0.22), in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
