import Foundation

public enum Dates {
    /// Data local no formato YYYY-MM-DD (fuso do aparelho; o servidor usa America/Sao_Paulo).
    public static func string(_ date: Date = .now) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    /// Totais: 1h50, 2h, 45 min.
    public static func hm(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        return h == 0 ? "\(m) min" : (m == 0 ? "\(h)h" : "\(h)h\(String(format: "%02d", m))")
    }

    /// Listas: 0:45, 1:30.
    public static func clock(_ minutes: Int) -> String { "\(minutes / 60):\(String(format: "%02d", minutes % 60))" }

    public static func shift(_ date: String, days: Int) -> String {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: date), let n = Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: d) else { return date }
        return f.string(from: n)
    }

    public static func days(from a: String, to b: String) -> Int {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let x = f.date(from: a), let y = f.date(from: b) else { return 0 }
        return Calendar(identifier: .gregorian).dateComponents([.day], from: x, to: y).day ?? 0
    }

    /// Segunda-feira da semana de `date`.
    public static func monday(_ date: String) -> String {
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: date) else { return date }
        let wd = Calendar(identifier: .gregorian).component(.weekday, from: d)  // 1 = domingo
        return shift(date, days: -((wd + 5) % 7))
    }
}
