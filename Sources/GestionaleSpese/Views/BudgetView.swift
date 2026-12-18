import SwiftUI

struct BudgetView: View {
    @Environment(DataStore.self) private var store
    @State private var month = Date()

    private var totalBudget: Double { store.data.budgets.values.reduce(0, +) }

    private var spentOnBudgeted: Double {
        store.data.budgets.keys.reduce(0) { $0 + store.spent(category: $1, in: month) }
    }

    /// Quanto del mese è passato (per capire se si sta spendendo troppo in fretta).
    private var monthProgress: Double {
        let cal = Fmt.calendar
        let interval = cal.monthInterval(month)
        let now = Date()
        if now < interval.start { return 0 }
        if now >= interval.end { return 1 }
        return now.timeIntervalSince(interval.start) / interval.duration
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageHeader(title: "Budget", subtitle: "Dai un limite mensile alle categorie di spesa") {
                    HStack(spacing: 12) {
                        MonthSwitcher(month: $month)
                        Button {
                            suggest()
                        } label: {
                            Label("Suggerisci dai miei dati", systemImage: "wand.and.stars")
                        }
                        .help("Imposta ogni budget alla media degli ultimi 3 mesi, arrotondata")
                    }
                }

                overview

                Card(padding: 12) {
                    VStack(spacing: 2) {
                        HStack {
                            Text("Categoria").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Speso").frame(width: 110, alignment: .trailing)
                            Text("Budget mensile").frame(width: 150, alignment: .trailing)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)

                        ForEach(Categories.expense) { cat in
                            BudgetRow(category: cat, month: month, monthProgress: monthProgress)
                        }
                    }
                }
            }
            .padding(28)
        }
    }

    private var overview: some View {
        let ratio = totalBudget > 0 ? spentOnBudgeted / totalBudget : 0
        let remaining = totalBudget - spentOnBudgeted
        return HStack(spacing: 16) {
            Card(hoverable: true) {
                HStack(spacing: 24) {
                    ZStack {
                        Circle()
                            .stroke(Theme.subtleFill, lineWidth: 14)
                        RingProgress(progress: ratio, color: BudgetColor.color(for: ratio))
                        VStack(spacing: 0) {
                            Text(Fmt.percent(ratio))
                                .font(.system(.title2, design: .rounded).weight(.bold))
                                .monospacedDigit()
                                .contentTransition(.numericText(value: ratio))
                            Text("usato").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 120, height: 120)

                    VStack(alignment: .leading, spacing: 10) {
                        Text(totalBudget > 0 ? (remaining >= 0 ? "Ti restano" : "Hai sforato di") : "Nessun budget impostato")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        if totalBudget > 0 {
                            AnimatedAmount(value: abs(remaining), color: remaining >= 0 ? Theme.income : Theme.expense)
                            Text("su \(Fmt.eur(totalBudget, decimals: false)) di budget totale")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Scrivi un importo accanto alle categorie qui sotto, oppure usa “Suggerisci dai miei dati”.")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
            }
            Card(hoverable: true) {
                VStack(alignment: .leading, spacing: 12) {
                    CardHeader(title: "Ritmo di spesa", icon: "hare.fill")
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Mese trascorso")
                            Spacer()
                            Text(Fmt.percent(monthProgress)).monospacedDigit()
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        ProgressCapsule(progress: monthProgress, color: Theme.net, height: 6)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Budget usato")
                            Spacer()
                            Text(Fmt.percent(ratio)).monospacedDigit()
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        ProgressCapsule(progress: ratio, color: BudgetColor.color(for: ratio), height: 6)
                    }
                    if totalBudget > 0 {
                        Label(
                            ratio <= monthProgress + 0.05 ? "Sei in linea, ottimo lavoro!" : "Stai spendendo più in fretta del previsto",
                            systemImage: ratio <= monthProgress + 0.05 ? "checkmark.seal.fill" : "exclamationmark.circle.fill"
                        )
                        .font(.callout.weight(.medium))
                        .foregroundStyle(ratio <= monthProgress + 0.05 ? Theme.income : Theme.warning)
                    }
                }
            }
            .frame(width: 340)
        }
    }

    private func suggest() {
        var count = 0
        for cat in Categories.expense {
            let avg = store.averageSpent(category: cat.id, months: 3)
            if avg > 0 {
                let rounded = (avg / 10).rounded(.up) * 10
                store.setBudget(rounded, for: cat.id)
                count += 1
            }
        }
        store.showToast(count > 0 ? "Budget suggeriti per \(count) categorie" : "Servono almeno un paio di mesi di spese",
                        icon: count > 0 ? "wand.and.stars" : "info.circle.fill")
    }
}

private struct RingProgress: View {
    let progress: Double
    let color: Color
    @State private var shown: Double = 0

    var body: some View {
        Circle()
            .trim(from: 0, to: min(shown, 1))
            .stroke(color.gradient, style: StrokeStyle(lineWidth: 14, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .onAppear { withAnimation(.spring(response: 1, dampingFraction: 0.8)) { shown = progress } }
            .onChange(of: progress) { _, v in withAnimation(Theme.snappy) { shown = v } }
    }
}

private struct BudgetRow: View {
    @Environment(DataStore.self) private var store
    let category: CategoryInfo
    let month: Date
    let monthProgress: Double

    @State private var text = ""
    @State private var hovering = false
    @FocusState private var focused: Bool

    private var budget: Double? { store.data.budgets[category.id] }
    private var spent: Double { store.spent(category: category.id, in: month) }

    var body: some View {
        let ratio = (budget ?? 0) > 0 ? spent / budget! : 0
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                IconBadge(icon: category.icon, color: category.color, size: 28)
                Text(category.name).font(.callout.weight(.medium))
                if let budget, budget > 0, ratio > monthProgress + 0.1, ratio <= 1 {
                    Image(systemName: "hare.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.warning)
                        .help("Stai spendendo più velocemente di quanto passa il mese")
                }
                if ratio > 1 {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.expense)
                        .help("Budget superato")
                }
                Spacer()
                Text(Fmt.eur(spent))
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(spent > 0 ? Color.primary : Color.secondary)
                    .frame(width: 110, alignment: .trailing)
                HStack(spacing: 4) {
                    TextField("—", text: $text)
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .focused($focused)
                        .onSubmit(commit)
                    Text("€").foregroundStyle(.secondary)
                }
                .frame(width: 150)
            }
            if let budget, budget > 0 {
                ProgressCapsule(progress: ratio, color: BudgetColor.color(for: ratio), height: 6)
                    .padding(.leading, 38)
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .leading)))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10).fill(hovering ? Theme.subtleFill : Color.clear))
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } }
        .onAppear { text = budget.map { Fmt.editableAmount($0) } ?? "" }
        .onChange(of: budget) { _, v in if !focused { text = v.map { Fmt.editableAmount($0) } ?? "" } }
        .onChange(of: focused) { _, isFocused in if !isFocused { commit() } }
        .animation(Theme.snappy, value: budget)
    }

    private func commit() {
        let value = Fmt.parseAmount(text)
        if value != budget {
            store.setBudget(value, for: category.id)
        }
        text = store.data.budgets[category.id].map { Fmt.editableAmount($0) } ?? ""
    }
}
