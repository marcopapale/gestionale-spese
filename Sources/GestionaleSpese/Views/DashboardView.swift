import SwiftUI

struct DashboardView: View {
    @Environment(DataStore.self) private var store
    @Binding var selection: AppSection?
    @State private var month = Date()

    /// Aggiornato quando l'app torna in primo piano, così il saluto segue l'orario.
    @State private var now = Date()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageHeader(title: Greeting.text(name: store.data.settings.userName, at: now), subtitle: "Ecco come vanno le tue finanze") {
                    MonthSwitcher(month: $month)
                }

                if store.data.isEmpty {
                    WelcomeCard(selection: $selection)
                        .transition(.scale(scale: 0.95).combined(with: .opacity))
                } else {
                    kpis
                    HStack(alignment: .top, spacing: 20) {
                        CashFlowChart(flows: store.monthlyFlows(months: 12, until: month))
                            .id(Fmt.calendar.startOfMonth(month))
                        CategoryDonut(title: "Spese di \(Fmt.monthYear(month))", slices: store.byCategory(.expense, in: month))
                            .frame(width: 340)
                    }
                    HStack(alignment: .top, spacing: 20) {
                        WorthChart(points: store.netWorthHistory())
                        UpcomingPaymentsCard(payments: store.upcomingPayments(days: 30))
                            .frame(width: 340)
                    }
                    BudgetSummaryCard(month: month, selection: $selection)
                }
            }
            .padding(28)
            .animation(Theme.snappy, value: store.data.isEmpty)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            now = Date()
        }
    }

    private var kpis: some View {
        let income = store.total(.income, in: month)
        let expense = store.total(.expense, in: month)
        let net = income - expense
        let rate = income > 0 ? net / income : 0
        let previous = Fmt.calendar.date(byAdding: .month, value: -1, to: month) ?? month
        let prevExpense = store.total(.expense, in: previous)
        let expenseDelta = prevExpense > 0 ? (expense - prevExpense) / prevExpense : 0

        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 16)], spacing: 16) {
            KPICard(
                title: "Entrate del mese",
                value: income,
                icon: "arrow.down.left",
                tint: Theme.income,
                footnote: "Ricorrenti: \(Fmt.eur(store.recurringMonthly(.income), decimals: false))/mese"
            )
            KPICard(
                title: "Spese del mese",
                value: expense,
                icon: "arrow.up.right",
                tint: Theme.expense,
                footnote: prevExpense > 0 ? "\(Fmt.percent(expenseDelta, signed: true)) rispetto al mese prima" : "Fisse: \(Fmt.eur(store.recurringMonthly(.expense), decimals: false))/mese",
                footnoteColor: expenseDelta > 0.05 ? Theme.expense : (expenseDelta < -0.05 ? Theme.income : .secondary)
            )
            KPICard(
                title: "Risparmio del mese",
                value: net,
                icon: "leaf.fill",
                tint: Theme.net,
                footnote: income > 0 ? "Tasso di risparmio \(Fmt.percent(rate))" : nil,
                footnoteColor: rate >= 0.2 ? Theme.income : (rate < 0 ? Theme.expense : .secondary),
                signed: true
            )
            KPICard(
                title: "Patrimonio",
                value: store.netWorth,
                icon: "banknote.fill",
                tint: Theme.savings,
                footnote: "Liquidità \(Fmt.eur(store.netWorth(group: .liquidity), decimals: false))"
            )
        }
    }
}

// MARK: - Benvenuto

private struct WelcomeCard: View {
    @Environment(DataStore.self) private var store
    @Binding var selection: AppSection?
    @State private var appeared = 0
    @State private var nameDraft = ""

    private var nameField: some View {
        HStack(spacing: 10) {
            Text("Come ti chiami?").font(.headline)
            TextField("Il tuo nome", text: $nameDraft, prompt: Text("Il tuo nome"))
                .textFieldStyle(.roundedBorder)
                .controlSize(.large)
                .frame(maxWidth: 240)
                .onSubmit(saveName)
            Button("Salva", action: saveName)
                .controlSize(.large)
                .disabled(Greeting.clean(nameDraft).isEmpty)
        }
    }

    private func saveName() {
        let name = Greeting.clean(nameDraft)
        guard !name.isEmpty else { return }
        withAnimation(Theme.snappy) { store.data.settings.userName = name }
    }

    var body: some View {
        Card(padding: 32) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 16) {
                    IconBadge(icon: "sparkles", color: Theme.net, size: 54)
                        .symbolEffect(.bounce, value: appeared)
                        .onAppear { appeared += 1 }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Benvenuto nel tuo gestionale")
                            .font(.title2.weight(.bold))
                        Text("Tutti i dati restano su questo Mac, con backup automatici giornalieri.")
                            .foregroundStyle(.secondary)
                    }
                }
                if Greeting.clean(store.data.settings.userName).isEmpty {
                    nameField
                        .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .leading)))
                }
                HStack(spacing: 14) {
                    step(icon: "arrow.down.left.circle.fill", color: Theme.income, title: "Aggiungi le entrate", text: "Stipendio, fatture, bonus…", section: .incomes)
                    step(icon: "arrow.up.right.circle.fill", color: Theme.expense, title: "Registra le spese", text: "Mutuo, bollette, abbonamenti…", section: .expenses)
                    step(icon: "banknote.fill", color: Theme.savings, title: "Inserisci i risparmi", text: "Conti, crypto, azioni, ETF…", section: .savings)
                }
                HStack {
                    Text("Vuoi prima dare un'occhiata?")
                        .foregroundStyle(.secondary)
                    Button("Carica dati di esempio") { store.loadSampleData() }
                        .buttonStyle(.link)
                    Spacer()
                }
                .font(.callout)
            }
        }
    }

    private func step(icon: String, color: Color, title: String, text: String, section: AppSection) -> some View {
        Button {
            selection = section
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                IconBadge(icon: icon, color: color, size: 36)
                Text(title).font(.headline)
                Text(text).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(color.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(color.opacity(0.2)))
        }
        .buttonStyle(BouncyButtonStyle())
    }
}

// MARK: - Prossimi pagamenti

private struct UpcomingPaymentsCard: View {
    let payments: [UpcomingPayment]
    @State private var hovered: String?

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    CardHeader(title: "Prossimi addebiti", subtitle: "Nei prossimi 30 giorni", icon: "calendar.badge.clock")
                    Spacer()
                    Text(Fmt.eur(payments.reduce(0) { $0 + $1.transaction.amount }, decimals: false))
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(Theme.expense)
                }
                if payments.isEmpty {
                    Text("Nessun addebito ricorrente in arrivo.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else {
                    ScrollView {
                        VStack(spacing: 2) {
                            ForEach(payments) { p in
                                row(p)
                            }
                        }
                    }
                    .frame(maxHeight: 230)
                }
            }
        }
    }

    private func row(_ p: UpcomingPayment) -> some View {
        let cat = Categories.info(p.transaction.category, kind: .expense)
        let days = Fmt.calendar.dateComponents([.day], from: Fmt.calendar.startOfDay(for: Date()), to: p.date).day ?? 0
        return HStack(spacing: 10) {
            IconBadge(icon: cat.icon, color: cat.color, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(p.transaction.title).font(.callout.weight(.medium)).lineLimit(1)
                Text("\(Fmt.shortDay(p.date)) · \(Fmt.relative(p.date))")
                    .font(.caption)
                    .foregroundStyle(days <= 3 ? Theme.warning : .secondary)
            }
            Spacer()
            Text(Fmt.eur(p.transaction.amount))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(hovered == p.id ? Theme.subtleFill : Color.clear))
        .onHover { inside in withAnimation(.easeOut(duration: 0.12)) { hovered = inside ? p.id : nil } }
    }
}

// MARK: - Riepilogo budget

private struct BudgetSummaryCard: View {
    @Environment(DataStore.self) private var store
    let month: Date
    @Binding var selection: AppSection?

    var body: some View {
        let budgets = store.data.budgets.sorted { $0.key < $1.key }
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    CardHeader(title: "Budget del mese", subtitle: budgets.isEmpty ? "Imposta dei limiti di spesa per categoria" : nil, icon: "gauge.with.dots.needle.67percent")
                    Spacer()
                    Button(budgets.isEmpty ? "Imposta budget" : "Gestisci") { selection = .budget }
                        .buttonStyle(.link)
                }
                if !budgets.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 20)], spacing: 14) {
                        ForEach(budgets, id: \.key) { entry in
                            let cat = Categories.info(entry.key, kind: .expense)
                            let spent = store.spent(category: entry.key, in: month)
                            let ratio = spent / max(entry.value, 0.01)
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: cat.icon).foregroundStyle(cat.color)
                                    Text(cat.name).font(.callout.weight(.medium)).lineLimit(1)
                                    Spacer()
                                    Text("\(Fmt.eur(spent, decimals: false)) / \(Fmt.eur(entry.value, decimals: false))")
                                        .font(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(ratio > 1 ? Theme.expense : .secondary)
                                }
                                ProgressCapsule(progress: ratio, color: BudgetColor.color(for: ratio))
                            }
                        }
                    }
                }
            }
        }
    }
}

enum BudgetColor {
    static func color(for ratio: Double) -> Color {
        if ratio > 1 { return Theme.expense }
        if ratio > 0.8 { return Theme.warning }
        return Theme.income
    }
}
