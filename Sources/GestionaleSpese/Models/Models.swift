import Foundation
import SwiftUI

// MARK: - Tipo di movimento

enum TransactionKind: String, Codable, CaseIterable, Identifiable {
    case income
    case expense

    var id: String { rawValue }

    var title: String {
        switch self {
        case .income: return "Entrate"
        case .expense: return "Spese"
        }
    }

    var singular: String {
        switch self {
        case .income: return "entrata"
        case .expense: return "spesa"
        }
    }

    var icon: String {
        switch self {
        case .income: return "arrow.down.left.circle.fill"
        case .expense: return "arrow.up.right.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .income: return Theme.income
        case .expense: return Theme.expense
        }
    }

    var categories: [CategoryInfo] {
        switch self {
        case .income: return Categories.income
        case .expense: return Categories.expense
        }
    }
}

// MARK: - Ricorrenza

enum Recurrence: String, Codable, CaseIterable, Identifiable {
    case none
    case weekly
    case monthly
    case bimonthly
    case quarterly
    case semiannual
    case yearly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .none: return "Una tantum"
        case .weekly: return "Settimanale"
        case .monthly: return "Mensile"
        case .bimonthly: return "Bimestrale"
        case .quarterly: return "Trimestrale"
        case .semiannual: return "Semestrale"
        case .yearly: return "Annuale"
        }
    }

    /// Passo del calendario tra due occorrenze.
    var step: (component: Calendar.Component, value: Int)? {
        switch self {
        case .none: return nil
        case .weekly: return (.weekOfYear, 1)
        case .monthly: return (.month, 1)
        case .bimonthly: return (.month, 2)
        case .quarterly: return (.month, 3)
        case .semiannual: return (.month, 6)
        case .yearly: return (.year, 1)
        }
    }

    /// Quante volte al mese capita, in media (per stimare il costo mensile).
    var monthlyFactor: Double {
        switch self {
        case .none: return 0
        case .weekly: return 52.0 / 12.0
        case .monthly: return 1
        case .bimonthly: return 1.0 / 2.0
        case .quarterly: return 1.0 / 3.0
        case .semiannual: return 1.0 / 6.0
        case .yearly: return 1.0 / 12.0
        }
    }
}

// MARK: - Movimento (entrata o spesa)

struct Transaction: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String = ""
    var amount: Double = 0
    /// Data del movimento, oppure prima scadenza se ricorrente.
    var date: Date = Date()
    var category: String = "altro"
    var recurrence: Recurrence = .none
    var endDate: Date? = nil
    var paymentMethod: String = ""
    var note: String = ""

    init(id: UUID = UUID(), title: String = "", amount: Double = 0, date: Date = Date(),
         category: String = "altro", recurrence: Recurrence = .none, endDate: Date? = nil,
         paymentMethod: String = "", note: String = "") {
        self.id = id
        self.title = title
        self.amount = amount
        self.date = date
        self.category = category
        self.recurrence = recurrence
        self.endDate = endDate
        self.paymentMethod = paymentMethod
        self.note = note
    }

    enum CodingKeys: String, CodingKey {
        case id, title, amount, date, category, recurrence, endDate, paymentMethod, note
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? 0
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? Date()
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "altro"
        recurrence = try c.decodeIfPresent(Recurrence.self, forKey: .recurrence) ?? .none
        endDate = try c.decodeIfPresent(Date.self, forKey: .endDate)
        paymentMethod = try c.decodeIfPresent(String.self, forKey: .paymentMethod) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }

    var isRecurring: Bool { recurrence != .none }

    /// Stima del peso mensile (per i ricorrenti).
    var monthlyEquivalent: Double { amount * recurrence.monthlyFactor }

    /// Tutte le date in cui il movimento cade all'interno dell'intervallo [start, end).
    func occurrences(in interval: DateInterval, calendar: Calendar = .current) -> [Date] {
        guard let step = recurrence.step else {
            return (date >= interval.start && date < interval.end) ? [date] : []
        }
        var result: [Date] = []
        var index = 0
        var current = date
        // Limite di sicurezza: 20 anni settimanali
        while current < interval.end && index < 1100 {
            if let end = endDate, current > end { break }
            if current >= interval.start { result.append(current) }
            index += 1
            guard let next = calendar.date(byAdding: step.component, value: step.value * index, to: date) else { break }
            current = next
        }
        return result
    }

    func total(in interval: DateInterval, calendar: Calendar = .current) -> Double {
        Double(occurrences(in: interval, calendar: calendar).count) * amount
    }

    /// Prossima scadenza a partire da `from` (inclusa).
    func nextOccurrence(from: Date, calendar: Calendar = .current) -> Date? {
        guard isRecurring else { return date >= from ? date : nil }
        let window = DateInterval(start: from, duration: 60 * 60 * 24 * 400)
        return occurrences(in: window, calendar: calendar).first
    }
}

// MARK: - Categorie

struct CategoryInfo: Identifiable, Hashable {
    let id: String
    let name: String
    let icon: String
    let color: Color
}

enum Categories {
    static let expense: [CategoryInfo] = [
        CategoryInfo(id: "mutuo", name: "Mutuo / Affitto", icon: "house.fill", color: Color(red: 0.36, green: 0.42, blue: 0.95)),
        CategoryInfo(id: "bollette", name: "Bollette", icon: "bolt.fill", color: Color(red: 0.98, green: 0.72, blue: 0.18)),
        CategoryInfo(id: "abbonamenti", name: "Abbonamenti digitali", icon: "play.tv.fill", color: Color(red: 0.86, green: 0.30, blue: 0.62)),
        CategoryInfo(id: "addebiti", name: "Addebiti ricorrenti", icon: "arrow.triangle.2.circlepath", color: Color(red: 0.55, green: 0.40, blue: 0.95)),
        CategoryInfo(id: "carte", name: "Carte di credito", icon: "creditcard.fill", color: Color(red: 0.20, green: 0.62, blue: 0.92)),
        CategoryInfo(id: "finanziamenti", name: "Prestiti e finanziamenti", icon: "banknote.fill", color: Color(red: 0.45, green: 0.50, blue: 0.62)),
        CategoryInfo(id: "assicurazioni", name: "Assicurazioni", icon: "shield.lefthalf.filled", color: Color(red: 0.25, green: 0.70, blue: 0.70)),
        CategoryInfo(id: "spesa", name: "Spesa alimentare", icon: "cart.fill", color: Color(red: 0.30, green: 0.75, blue: 0.40)),
        CategoryInfo(id: "trasporti", name: "Auto e trasporti", icon: "car.fill", color: Color(red: 0.95, green: 0.50, blue: 0.25)),
        CategoryInfo(id: "salute", name: "Salute", icon: "cross.case.fill", color: Color(red: 0.93, green: 0.33, blue: 0.38)),
        CategoryInfo(id: "casa", name: "Casa e manutenzione", icon: "hammer.fill", color: Color(red: 0.62, green: 0.48, blue: 0.36)),
        CategoryInfo(id: "ristoranti", name: "Ristoranti e bar", icon: "fork.knife", color: Color(red: 0.98, green: 0.58, blue: 0.45)),
        CategoryInfo(id: "svago", name: "Svago e viaggi", icon: "airplane", color: Color(red: 0.20, green: 0.78, blue: 0.90)),
        CategoryInfo(id: "shopping", name: "Shopping", icon: "bag.fill", color: Color(red: 0.75, green: 0.45, blue: 0.85)),
        CategoryInfo(id: "tasse", name: "Tasse e imposte", icon: "building.columns.fill", color: Color(red: 0.50, green: 0.55, blue: 0.40)),
        CategoryInfo(id: "istruzione", name: "Istruzione", icon: "book.fill", color: Color(red: 0.35, green: 0.60, blue: 0.85)),
        CategoryInfo(id: "famiglia", name: "Famiglia e animali", icon: "pawprint.fill", color: Color(red: 0.90, green: 0.55, blue: 0.70)),
        CategoryInfo(id: "altro", name: "Altro", icon: "ellipsis.circle.fill", color: Color(red: 0.55, green: 0.57, blue: 0.62)),
    ]

    static let income: [CategoryInfo] = [
        CategoryInfo(id: "stipendio", name: "Stipendio", icon: "briefcase.fill", color: Color(red: 0.20, green: 0.75, blue: 0.52)),
        CategoryInfo(id: "freelance", name: "Lavoro autonomo / Fatture", icon: "doc.text.fill", color: Color(red: 0.25, green: 0.62, blue: 0.92)),
        CategoryInfo(id: "bonus", name: "Bonus e premi", icon: "gift.fill", color: Color(red: 0.98, green: 0.70, blue: 0.20)),
        CategoryInfo(id: "affitti", name: "Affitti percepiti", icon: "house.fill", color: Color(red: 0.55, green: 0.45, blue: 0.95)),
        CategoryInfo(id: "investimenti", name: "Dividendi e interessi", icon: "chart.line.uptrend.xyaxis", color: Color(red: 0.15, green: 0.70, blue: 0.75)),
        CategoryInfo(id: "rimborsi", name: "Rimborsi", icon: "arrow.uturn.backward.circle.fill", color: Color(red: 0.95, green: 0.50, blue: 0.40)),
        CategoryInfo(id: "vendite", name: "Vendite", icon: "tag.fill", color: Color(red: 0.85, green: 0.40, blue: 0.70)),
        CategoryInfo(id: "regali", name: "Regali", icon: "heart.fill", color: Color(red: 0.95, green: 0.38, blue: 0.48)),
        CategoryInfo(id: "altro", name: "Altro", icon: "ellipsis.circle.fill", color: Color(red: 0.55, green: 0.57, blue: 0.62)),
    ]

    static func info(_ id: String, kind: TransactionKind) -> CategoryInfo {
        let list = kind.categories
        return list.first { $0.id == id } ?? list[list.count - 1]
    }
}

// MARK: - Risparmi e investimenti

enum AssetGroup: String, CaseIterable, Identifiable {
    case liquidity
    case investment

    var id: String { rawValue }

    var title: String {
        switch self {
        case .liquidity: return "Liquidità"
        case .investment: return "Investimenti"
        }
    }
}

enum AssetKind: String, Codable, CaseIterable, Identifiable {
    case contoCorrente
    case contoDeposito
    case contanti
    case crypto
    case azioni
    case etf
    case obbligazioni
    case fondi
    case fondoPensione
    case immobili
    case altro

    var id: String { rawValue }

    var name: String {
        switch self {
        case .contoCorrente: return "Conto corrente"
        case .contoDeposito: return "Conto deposito"
        case .contanti: return "Contanti"
        case .crypto: return "Crypto"
        case .azioni: return "Azioni"
        case .etf: return "ETF"
        case .obbligazioni: return "Obbligazioni / BTP"
        case .fondi: return "Fondi comuni"
        case .fondoPensione: return "Fondo pensione"
        case .immobili: return "Immobili"
        case .altro: return "Altro"
        }
    }

    var icon: String {
        switch self {
        case .contoCorrente: return "building.columns.fill"
        case .contoDeposito: return "lock.square.stack.fill"
        case .contanti: return "eurosign.circle.fill"
        case .crypto: return "bitcoinsign.circle.fill"
        case .azioni: return "chart.line.uptrend.xyaxis"
        case .etf: return "chart.pie.fill"
        case .obbligazioni: return "doc.plaintext.fill"
        case .fondi: return "square.stack.3d.up.fill"
        case .fondoPensione: return "figure.walk"
        case .immobili: return "house.lodge.fill"
        case .altro: return "sparkles"
        }
    }

    var color: Color {
        switch self {
        case .contoCorrente: return Color(red: 0.30, green: 0.52, blue: 0.98)
        case .contoDeposito: return Color(red: 0.36, green: 0.72, blue: 0.95)
        case .contanti: return Color(red: 0.30, green: 0.78, blue: 0.50)
        case .crypto: return Color(red: 0.98, green: 0.62, blue: 0.15)
        case .azioni: return Color(red: 0.62, green: 0.42, blue: 0.98)
        case .etf: return Color(red: 0.88, green: 0.36, blue: 0.66)
        case .obbligazioni: return Color(red: 0.25, green: 0.70, blue: 0.68)
        case .fondi: return Color(red: 0.95, green: 0.45, blue: 0.40)
        case .fondoPensione: return Color(red: 0.55, green: 0.60, blue: 0.30)
        case .immobili: return Color(red: 0.62, green: 0.48, blue: 0.36)
        case .altro: return Color(red: 0.55, green: 0.57, blue: 0.62)
        }
    }

    var group: AssetGroup {
        switch self {
        case .contoCorrente, .contoDeposito, .contanti: return .liquidity
        default: return .investment
        }
    }

    /// Ha senso indicare quantità e simbolo (BTC, AAPL...)
    var hasTicker: Bool {
        switch self {
        case .crypto, .azioni, .etf, .obbligazioni, .fondi: return true
        default: return false
        }
    }
}

struct Valuation: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var value: Double
}

struct Asset: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String = ""
    var kind: AssetKind = .contoCorrente
    var institution: String = ""
    var ticker: String = ""
    var quantity: Double? = nil
    /// Capitale investito (per calcolare guadagno/perdita).
    var invested: Double? = nil
    var valuations: [Valuation] = []
    var note: String = ""

    init(id: UUID = UUID(), name: String = "", kind: AssetKind = .contoCorrente, institution: String = "",
         ticker: String = "", quantity: Double? = nil, invested: Double? = nil,
         valuations: [Valuation] = [], note: String = "") {
        self.id = id
        self.name = name
        self.kind = kind
        self.institution = institution
        self.ticker = ticker
        self.quantity = quantity
        self.invested = invested
        self.valuations = valuations
        self.note = note
    }

    enum CodingKeys: String, CodingKey {
        case id, name, kind, institution, ticker, quantity, invested, valuations, note
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        kind = try c.decodeIfPresent(AssetKind.self, forKey: .kind) ?? .altro
        institution = try c.decodeIfPresent(String.self, forKey: .institution) ?? ""
        ticker = try c.decodeIfPresent(String.self, forKey: .ticker) ?? ""
        quantity = try c.decodeIfPresent(Double.self, forKey: .quantity)
        invested = try c.decodeIfPresent(Double.self, forKey: .invested)
        valuations = try c.decodeIfPresent([Valuation].self, forKey: .valuations) ?? []
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }

    var sortedValuations: [Valuation] { valuations.sorted { $0.date < $1.date } }

    var currentValue: Double { sortedValuations.last?.value ?? 0 }

    var lastUpdate: Date? { sortedValuations.last?.date }

    /// Valore all'ultima rilevazione disponibile prima o uguale a `date`.
    func value(at date: Date) -> Double {
        sortedValuations.last { $0.date <= date }?.value ?? 0
    }

    var gain: Double? {
        guard let invested, invested > 0 else { return nil }
        return currentValue - invested
    }

    var gainPercent: Double? {
        guard let invested, invested > 0 else { return nil }
        return (currentValue - invested) / invested
    }
}

// MARK: - Archivio completo

/// Aspetto dell'app: automatico (come il Mac), chiaro o scuro.
enum AppAppearance: String, Codable, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "Automatico"
        case .light: return "Chiaro"
        case .dark: return "Scuro"
        }
    }
}

struct AppSettings: Codable, Equatable {
    /// Nome usato nel saluto della dashboard (vuoto = saluto senza nome).
    var userName: String = ""
    var appearance: AppAppearance = .system
    var autoBackup: Bool = true
    var backupRetention: Int = 30
    var backupFolderPath: String? = nil

    init() {}

    enum CodingKeys: String, CodingKey { case userName, appearance, autoBackup, backupRetention, backupFolderPath }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        userName = try c.decodeIfPresent(String.self, forKey: .userName) ?? ""
        // Un valore sconosciuto non deve rendere illeggibile l'intero archivio.
        appearance = (try? c.decodeIfPresent(AppAppearance.self, forKey: .appearance)) ?? .system
        autoBackup = try c.decodeIfPresent(Bool.self, forKey: .autoBackup) ?? true
        backupRetention = try c.decodeIfPresent(Int.self, forKey: .backupRetention) ?? 30
        backupFolderPath = try c.decodeIfPresent(String.self, forKey: .backupFolderPath)
    }
}

struct AppData: Codable {
    static let currentSchema = 1

    var schemaVersion: Int = AppData.currentSchema
    var incomes: [Transaction] = []
    var expenses: [Transaction] = []
    var assets: [Asset] = []
    /// Budget mensile per categoria di spesa (id categoria -> limite).
    var budgets: [String: Double] = [:]
    var settings: AppSettings = AppSettings()

    init() {}

    enum CodingKeys: String, CodingKey { case schemaVersion, incomes, expenses, assets, budgets, settings }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? AppData.currentSchema
        incomes = try c.decodeIfPresent([Transaction].self, forKey: .incomes) ?? []
        expenses = try c.decodeIfPresent([Transaction].self, forKey: .expenses) ?? []
        assets = try c.decodeIfPresent([Asset].self, forKey: .assets) ?? []
        budgets = try c.decodeIfPresent([String: Double].self, forKey: .budgets) ?? [:]
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
    }

    var isEmpty: Bool { incomes.isEmpty && expenses.isEmpty && assets.isEmpty }

    /// Come `isEmpty`, ma tiene conto anche dei budget: non c'è proprio nulla da salvare.
    var hasNoRecords: Bool { isEmpty && budgets.isEmpty }

    subscript(kind: TransactionKind) -> [Transaction] {
        get { kind == .income ? incomes : expenses }
        set {
            if kind == .income { incomes = newValue } else { expenses = newValue }
        }
    }
}
