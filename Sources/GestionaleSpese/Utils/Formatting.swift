import Foundation

enum Fmt {
    static let locale = Locale(identifier: "it_IT")

    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = locale
        cal.firstWeekday = 2
        return cal
    }()

    static func eur(_ value: Double, decimals: Bool = true) -> String {
        value.formatted(
            .currency(code: "EUR")
                .locale(locale)
                .precision(.fractionLength(decimals ? 2 : 0))
        )
    }

    static func signedEur(_ value: Double) -> String {
        (value >= 0 ? "+" : "−") + eur(abs(value))
    }

    /// Formato compatto per gli assi dei grafici: 1,2k €
    static func compact(_ value: Double) -> String {
        let v = abs(value)
        let sign = value < 0 ? "−" : ""
        if v >= 1_000_000 {
            return sign + (v / 1_000_000).formatted(.number.locale(locale).precision(.fractionLength(0...1))) + "M €"
        } else if v >= 1_000 {
            return sign + (v / 1_000).formatted(.number.locale(locale).precision(.fractionLength(0...1))) + "k €"
        }
        return sign + v.formatted(.number.locale(locale).precision(.fractionLength(0))) + " €"
    }

    static func percent(_ value: Double, signed: Bool = false) -> String {
        let s = abs(value).formatted(.percent.locale(locale).precision(.fractionLength(0...1)))
        if signed { return (value >= 0 ? "+" : "−") + s }
        return value < 0 ? "−" + s : s
    }

    static func number(_ value: Double, maxDecimals: Int = 8) -> String {
        value.formatted(.number.locale(locale).precision(.fractionLength(0...maxDecimals)))
    }

    private static let monthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = "LLLL yyyy"
        return f
    }()

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = "d MMM yyyy"
        return f
    }()

    private static let shortDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = "EEE d MMM"
        return f
    }()

    private static let timestampFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = "d MMM yyyy, HH:mm"
        return f
    }()

    static func monthYear(_ date: Date) -> String {
        monthYearFormatter.string(from: date).capitalized(with: locale)
    }

    static func day(_ date: Date) -> String { dayFormatter.string(from: date) }

    static func shortDay(_ date: Date) -> String { shortDayFormatter.string(from: date).capitalized(with: locale) }

    static func timestamp(_ date: Date) -> String { timestampFormatter.string(from: date) }

    static func relative(_ date: Date) -> String {
        let cal = calendar
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: date)).day ?? 0
        switch days {
        case 0: return "Oggi"
        case 1: return "Domani"
        case 2...: return "Tra \(days) giorni"
        case -1: return "Ieri"
        default: return "\(-days) giorni fa"
        }
    }

    static func bytes(_ count: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: count, countStyle: .file)
    }

    /// Interpreta importi scritti all'italiana o all'inglese: "1.250,50", "1250,5", "1250.50".
    static func parseAmount(_ text: String) -> Double? {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00a0}", with: "")
        guard !s.isEmpty else { return nil }
        if s.contains(",") {
            s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else if s.filter({ $0 == "." }).count > 1 {
            s = s.replacingOccurrences(of: ".", with: "")
        }
        return Double(s)
    }

    static func editableAmount(_ value: Double) -> String {
        value == 0 ? "" : value.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...2)))
    }

    static func editableNumber(_ value: Double?) -> String {
        guard let value else { return "" }
        return value.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...8)))
    }
}

extension Calendar {
    func startOfMonth(_ date: Date) -> Date {
        dateInterval(of: .month, for: date)?.start ?? date
    }

    func monthInterval(_ date: Date) -> DateInterval {
        dateInterval(of: .month, for: date) ?? DateInterval(start: date, duration: 60 * 60 * 24 * 30)
    }

    /// Gli ultimi `count` mesi fino a `date` compreso (inizio di ciascun mese).
    func lastMonths(_ count: Int, until date: Date = Date()) -> [Date] {
        let start = startOfMonth(date)
        return (0..<count).reversed().compactMap { self.date(byAdding: .month, value: -$0, to: start) }
    }
}
