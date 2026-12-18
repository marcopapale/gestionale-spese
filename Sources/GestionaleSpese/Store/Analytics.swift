import Foundation

struct MonthFlow: Identifiable, Hashable {
    let month: Date
    let income: Double
    let expense: Double
    var net: Double { income - expense }
    var id: Date { month }
}

struct CategorySlice: Identifiable, Hashable {
    let category: CategoryInfo
    let amount: Double
    var id: String { category.id }
}

struct CategoryMonthAmount: Identifiable, Hashable {
    let month: Date
    let category: CategoryInfo
    let amount: Double
    var id: String { "\(month.timeIntervalSince1970)-\(category.id)" }
}

struct WorthPoint: Identifiable, Hashable {
    let date: Date
    let value: Double
    var id: Date { date }
}

struct UpcomingPayment: Identifiable, Hashable {
    let transaction: Transaction
    let date: Date
    var id: String { "\(transaction.id)-\(date.timeIntervalSince1970)" }
}

@MainActor
extension DataStore {
    var calendar: Calendar { Fmt.calendar }

    func total(_ kind: TransactionKind, in month: Date) -> Double {
        let interval = calendar.monthInterval(month)
        return data[kind].reduce(0) { $0 + $1.total(in: interval, calendar: calendar) }
    }

    func total(_ kind: TransactionKind, year date: Date) -> Double {
        guard let interval = calendar.dateInterval(of: .year, for: date) else { return 0 }
        return data[kind].reduce(0) { $0 + $1.total(in: interval, calendar: calendar) }
    }

    func monthlyFlows(months: Int = 12, until date: Date = Date()) -> [MonthFlow] {
        calendar.lastMonths(months, until: date).map { m in
            MonthFlow(month: m, income: total(.income, in: m), expense: total(.expense, in: m))
        }
    }

    func byCategory(_ kind: TransactionKind, in month: Date) -> [CategorySlice] {
        let interval = calendar.monthInterval(month)
        var sums: [String: Double] = [:]
        for t in data[kind] {
            let v = t.total(in: interval, calendar: calendar)
            if v > 0 { sums[t.category, default: 0] += v }
        }
        return sums
            .map { CategorySlice(category: Categories.info($0.key, kind: kind), amount: $0.value) }
            .sorted { $0.amount > $1.amount }
    }

    func categoryHistory(_ kind: TransactionKind, months: Int = 12, until date: Date = Date()) -> [CategoryMonthAmount] {
        var result: [CategoryMonthAmount] = []
        for m in calendar.lastMonths(months, until: date) {
            for slice in byCategory(kind, in: m) {
                result.append(CategoryMonthAmount(month: m, category: slice.category, amount: slice.amount))
            }
        }
        return result
    }

    func spent(category: String, in month: Date) -> Double {
        let interval = calendar.monthInterval(month)
        return data.expenses
            .filter { $0.category == category }
            .reduce(0) { $0 + $1.total(in: interval, calendar: calendar) }
    }

    /// Media della spesa per categoria sugli ultimi N mesi completi.
    func averageSpent(category: String, months: Int = 3) -> Double {
        let current = calendar.startOfMonth(Date())
        let past = (1...months).compactMap { calendar.date(byAdding: .month, value: -$0, to: current) }
        guard !past.isEmpty else { return 0 }
        return past.reduce(0) { $0 + spent(category: category, in: $1) } / Double(past.count)
    }

    func recurringMonthly(_ kind: TransactionKind) -> Double {
        let now = Date()
        return data[kind]
            .filter { $0.isRecurring && ($0.endDate ?? .distantFuture) >= now }
            .reduce(0) { $0 + $1.monthlyEquivalent }
    }

    func upcomingPayments(days: Int = 30) -> [UpcomingPayment] {
        let start = calendar.startOfDay(for: Date())
        let interval = DateInterval(start: start, duration: Double(days) * 86_400)
        return data.expenses
            .filter { $0.isRecurring }
            .flatMap { t in t.occurrences(in: interval, calendar: calendar).map { UpcomingPayment(transaction: t, date: $0) } }
            .sorted { $0.date < $1.date }
    }

    // MARK: - Patrimonio

    var netWorth: Double { data.assets.reduce(0) { $0 + $1.currentValue } }

    func netWorth(group: AssetGroup) -> Double {
        data.assets.filter { $0.kind.group == group }.reduce(0) { $0 + $1.currentValue }
    }

    func netWorth(at date: Date) -> Double {
        data.assets.reduce(0) { $0 + $1.value(at: date) }
    }

    var totalGain: Double? {
        let gains = data.assets.compactMap { $0.gain }
        return gains.isEmpty ? nil : gains.reduce(0, +)
    }

    func netWorthHistory(months: Int = 12) -> [WorthPoint] {
        guard !data.assets.isEmpty else { return [] }
        var points: [WorthPoint] = calendar.lastMonths(months).compactMap { start in
            guard let end = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: start) else { return nil }
            return WorthPoint(date: min(end, Date()), value: netWorth(at: end))
        }
        // Rimuove i mesi iniziali vuoti (prima della prima rilevazione)
        while let first = points.first, first.value == 0, points.count > 1 { points.removeFirst() }
        return points
    }

    func allocation() -> [(kind: AssetKind, value: Double)] {
        var sums: [AssetKind: Double] = [:]
        for a in data.assets { sums[a.kind, default: 0] += a.currentValue }
        return sums.filter { $0.value > 0 }.map { (kind: $0.key, value: $0.value) }.sorted { $0.value > $1.value }
    }

    /// Variazione del patrimonio rispetto a 30 giorni fa.
    var netWorthChange30d: Double {
        guard let past = calendar.date(byAdding: .day, value: -30, to: Date()) else { return 0 }
        return netWorth - netWorth(at: past)
    }
}
