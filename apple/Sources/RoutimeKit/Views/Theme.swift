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
    @ViewBuilder var content: Content

    init(_ title: String? = nil, systemImage: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title; self.systemImage = systemImage; self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Label(title, systemImage: systemImage ?? "circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .labelStyle(.titleAndIcon)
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
