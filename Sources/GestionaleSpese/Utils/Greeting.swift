import Foundation

enum Greeting {
    /// Lunghezza massima del nome, per non spezzare il titolo della dashboard.
    static let maxNameLength = 40

    static func clean(_ name: String) -> String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
    }

    /// Saluto in base all'orario, con il nome se impostato: "Buongiorno Marco".
    static func text(name: String, at date: Date = Date()) -> String {
        let trimmed = clean(name)
        let salute = salute(hour: Fmt.calendar.component(.hour, from: date))
        return trimmed.isEmpty ? salute : "\(salute) \(trimmed)"
    }

    static func salute(hour: Int) -> String {
        switch hour {
        case 5..<12: return "Buongiorno"
        case 12..<18: return "Buon pomeriggio"
        case 18..<23: return "Buonasera"
        default: return "Ciao"
        }
    }
}
