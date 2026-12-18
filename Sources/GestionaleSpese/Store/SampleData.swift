import Foundation

/// Dati dimostrativi per provare l'app (si possono azzerare da "Dati e backup").
enum SampleData {
    private struct Rng {
        var state: UInt64
        mutating func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 11) / Double(1 << 53)
        }
        mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
    }

    static func make() -> AppData {
        let cal = Fmt.calendar
        var rng = Rng(state: 42)
        let now = Date()
        let thisMonth = cal.startOfMonth(now)
        func monthStart(_ offset: Int) -> Date { cal.date(byAdding: .month, value: offset, to: thisMonth)! }
        func day(_ offset: Int, _ d: Int) -> Date { cal.date(byAdding: .day, value: d - 1, to: monthStart(offset))! }

        var data = AppData()

        // Entrate
        data.incomes.append(Transaction(title: "Stipendio", amount: 2450, date: day(-11, 27), category: "stipendio", recurrence: .monthly, paymentMethod: "Conto corrente"))
        data.incomes.append(Transaction(title: "Tredicesima", amount: 2300, date: day(-(cal.component(.month, from: now) % 12), 15), category: "bonus"))
        for offset in stride(from: -11, through: 0, by: 2) {
            data.incomes.append(Transaction(title: "Progetto freelance", amount: (rng.range(300, 900) / 10).rounded() * 10, date: day(offset, 12), category: "freelance"))
        }
        data.incomes.append(Transaction(title: "Cedola BTP", amount: 87.5, date: day(-9, 1), category: "investimenti", recurrence: .semiannual))
        data.incomes.append(Transaction(title: "Rimborso 730", amount: 640, date: day(-5, 20), category: "rimborsi"))

        // Spese ricorrenti
        data.expenses += [
            Transaction(title: "Rata mutuo", amount: 720, date: day(-11, 5), category: "mutuo", recurrence: .monthly, paymentMethod: "Addebito SDD"),
            Transaction(title: "Luce", amount: 78, date: day(-11, 18), category: "bollette", recurrence: .bimonthly, paymentMethod: "Addebito SDD"),
            Transaction(title: "Gas", amount: 95, date: day(-10, 18), category: "bollette", recurrence: .bimonthly, paymentMethod: "Addebito SDD"),
            Transaction(title: "Fibra internet", amount: 27.9, date: day(-11, 10), category: "bollette", recurrence: .monthly),
            Transaction(title: "Telefono", amount: 9.99, date: day(-11, 3), category: "bollette", recurrence: .monthly),
            Transaction(title: "Netflix", amount: 13.99, date: day(-11, 14), category: "abbonamenti", recurrence: .monthly, paymentMethod: "Carta di credito"),
            Transaction(title: "Spotify", amount: 11.99, date: day(-11, 22), category: "abbonamenti", recurrence: .monthly, paymentMethod: "Carta di credito"),
            Transaction(title: "iCloud+", amount: 2.99, date: day(-11, 8), category: "abbonamenti", recurrence: .monthly, paymentMethod: "Carta di credito"),
            Transaction(title: "Palestra", amount: 49, date: day(-11, 1), category: "addebiti", recurrence: .monthly),
            Transaction(title: "Assicurazione auto", amount: 540, date: day(-7, 15), category: "assicurazioni", recurrence: .yearly),
            Transaction(title: "Canone conto", amount: 4, date: day(-11, 30), category: "addebiti", recurrence: .monthly),
            Transaction(title: "TARI", amount: 180, date: day(-8, 16), category: "tasse", recurrence: .semiannual),
        ]

        // Spese variabili
        for offset in -11...0 {
            let lastDay = offset == 0 ? cal.component(.day, from: now) : 28
            for week in 0..<4 {
                let d = min(2 + week * 7, lastDay)
                if offset == 0 && 2 + week * 7 > lastDay { break }
                data.expenses.append(Transaction(title: "Spesa supermercato", amount: (rng.range(45, 110) * 100).rounded() / 100, date: day(offset, d), category: "spesa", paymentMethod: "Bancomat"))
            }
            data.expenses.append(Transaction(title: "Estratto conto carta", amount: (rng.range(180, 420) * 100).rounded() / 100, date: day(offset, min(15, lastDay)), category: "carte", paymentMethod: "Carta di credito"))
            data.expenses.append(Transaction(title: "Carburante", amount: (rng.range(50, 90) * 100).rounded() / 100, date: day(offset, min(9, lastDay)), category: "trasporti", paymentMethod: "Bancomat"))
            if rng.next() > 0.3 {
                data.expenses.append(Transaction(title: "Cena fuori", amount: (rng.range(35, 90) * 100).rounded() / 100, date: day(offset, min(20, lastDay)), category: "ristoranti", paymentMethod: "Carta di credito"))
            }
            if rng.next() > 0.6 {
                data.expenses.append(Transaction(title: "Farmacia", amount: (rng.range(12, 60) * 100).rounded() / 100, date: day(offset, min(11, lastDay)), category: "salute"))
            }
            if rng.next() > 0.7 {
                data.expenses.append(Transaction(title: "Acquisto online", amount: (rng.range(25, 160) * 100).rounded() / 100, date: day(offset, min(24, lastDay)), category: "shopping", paymentMethod: "Carta di credito"))
            }
        }
        data.expenses.append(Transaction(title: "Weekend al mare", amount: 380, date: day(-5, 12), category: "svago"))
        data.expenses.append(Transaction(title: "Tagliando auto", amount: 260, date: day(-3, 7), category: "trasporti"))

        // Budget
        data.budgets = ["spesa": 350, "ristoranti": 120, "abbonamenti": 35, "trasporti": 150, "shopping": 120, "carte": 400]

        // Risparmi e investimenti
        func history(start: Double, drift: Double, volatility: Double, months: Int = 12) -> [Valuation] {
            var v = start
            return (0..<months).map { i in
                let date = cal.date(byAdding: .day, value: 27, to: monthStart(i - months + 1))!
                let point = Valuation(date: min(date, now), value: (v * 100).rounded() / 100)
                v = max(0, v * (1 + drift + rng.range(-volatility, volatility)))
                return point
            }
        }
        data.assets = [
            Asset(name: "Conto principale", kind: .contoCorrente, institution: "La mia banca", valuations: history(start: 5200, drift: 0.02, volatility: 0.05)),
            Asset(name: "Conto deposito vincolato", kind: .contoDeposito, institution: "Banca online", valuations: history(start: 12000, drift: 0.003, volatility: 0)),
            Asset(name: "ETF MSCI World", kind: .etf, institution: "Broker", ticker: "SWDA", quantity: 95, invested: 8200, valuations: history(start: 8000, drift: 0.012, volatility: 0.03)),
            Asset(name: "Bitcoin", kind: .crypto, institution: "Exchange", ticker: "BTC", quantity: 0.045, invested: 2500, valuations: history(start: 2300, drift: 0.02, volatility: 0.12)),
            Asset(name: "Azioni Apple", kind: .azioni, institution: "Broker", ticker: "AAPL", quantity: 12, invested: 2000, valuations: history(start: 2050, drift: 0.008, volatility: 0.05)),
            Asset(name: "BTP Valore", kind: .obbligazioni, institution: "Broker", ticker: "BTP", invested: 5000, valuations: history(start: 5000, drift: 0.002, volatility: 0.004)),
            Asset(name: "Contanti", kind: .contanti, valuations: [Valuation(date: now, value: 300)]),
        ]
        return data
    }
}
