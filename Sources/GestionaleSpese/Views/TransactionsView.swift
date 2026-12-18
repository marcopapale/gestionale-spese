import SwiftUI

struct TransactionsView: View {
    let kind: TransactionKind
    @Binding var pendingCommand: AppCommand?

    @Environment(DataStore.self) private var store
    @State private var month = Date()
    @State private var search = ""
    @State private var categoryFilter: String?
    @State private var typeFilter: TypeFilter = .all
    @State private var editing: EditorItem?
    @State private var hoveredID: UUID?
    @State private var pendingDelete: Transaction?
    @Namespace private var chipNamespace
    @Namespace private var typeNamespace

    enum TypeFilter: String, CaseIterable, Identifiable {
        case all = "Tutte"
        case recurring = "Ricorrenti"
        case oneOff = "Una tantum"
        var id: String { rawValue }
    }

    struct EditorItem: Identifiable {
        let id = UUID()
        let transaction: Transaction?
    }

    private var all: [Transaction] { store.transactions(kind) }

    private var usedCategories: [CategoryInfo] {
        let used = Set(all.map(\.category))
        return kind.categories.filter { used.contains($0.id) }
    }

    private var filtered: [Transaction] {
        all.filter { t in
            if let categoryFilter, t.category != categoryFilter { return false }
            switch typeFilter {
            case .all: break
            case .recurring: if !t.isRecurring { return false }
            case .oneOff: if t.isRecurring { return false }
            }
            if !search.isEmpty {
                let q = search.lowercased()
                let cat = Categories.info(t.category, kind: kind).name.lowercased()
                if !(t.title.lowercased().contains(q) || t.note.lowercased().contains(q) || t.paymentMethod.lowercased().contains(q) || cat.contains(q)) {
                    return false
                }
            }
            return true
        }
    }

    private var recurring: [Transaction] {
        filtered.filter(\.isRecurring).sorted { $0.monthlyEquivalent > $1.monthlyEquivalent }
    }

    /// Movimenti una tantum raggruppati per mese, dal più recente.
    private var oneOffGroups: [(month: Date, items: [Transaction])] {
        let cal = Fmt.calendar
        let groups = Dictionary(grouping: filtered.filter { !$0.isRecurring }) { cal.startOfMonth($0.date) }
        return groups
            .map { (month: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.month > $1.month }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageHeader(
                    title: kind.title,
                    subtitle: kind == .income ? "Il registro dei tuoi guadagni" : "Tutte le uscite, fisse e variabili"
                ) {
                    HStack(spacing: 12) {
                        MonthSwitcher(month: $month)
                        PrimaryButton(title: kind == .income ? "Nuova entrata" : "Nuova spesa", icon: "plus", tint: kind.color) {
                            editing = EditorItem(transaction: nil)
                        }
                    }
                }

                if all.isEmpty {
                    Card {
                        EmptyStateView(
                            icon: kind == .income ? "tray.and.arrow.down.fill" : "cart.fill",
                            title: kind == .income ? "Nessuna entrata registrata" : "Nessuna spesa registrata",
                            message: kind == .income
                                ? "Aggiungi lo stipendio come entrata mensile ricorrente: verrà conteggiato automaticamente ogni mese."
                                : "Inserisci mutuo, bollette e abbonamenti come spese ricorrenti, e le altre spese man mano che capitano.",
                            actionTitle: kind == .income ? "Aggiungi entrata" : "Aggiungi spesa"
                        ) {
                            editing = EditorItem(transaction: nil)
                        }
                    }
                } else {
                    summary
                    HStack(alignment: .top, spacing: 20) {
                        CategoryHistoryChart(kind: kind, items: store.categoryHistory(kind, months: 12, until: month))
                            .id(Fmt.calendar.startOfMonth(month))
                        CategoryDonut(
                            title: Fmt.monthYear(month),
                            slices: store.byCategory(kind, in: month),
                            emptyMessage: kind == .income ? "Nessuna entrata in questo mese" : "Nessuna spesa in questo mese"
                        )
                        .frame(width: 320)
                    }
                    filters
                    list
                }
            }
            .padding(28)
        }
        .searchable(text: $search, placement: .toolbar, prompt: "Cerca \(kind == .income ? "entrate" : "spese")")
        .sheet(item: $editing) { item in
            TransactionEditor(kind: kind, transaction: item.transaction) { saved in
                withAnimation(Theme.snappy) { store.upsert(saved, kind: kind) }
            }
        }
        .confirmationDialog(
            "Eliminare \"\(pendingDelete?.title ?? "")\"?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Elimina", role: .destructive) {
                if let t = pendingDelete {
                    withAnimation(Theme.snappy) { store.delete(t, kind: kind) }
                }
                pendingDelete = nil
            }
            Button("Annulla", role: .cancel) { pendingDelete = nil }
        } message: {
            Text(pendingDelete?.isRecurring == true ? "È una voce ricorrente: sparirà da tutti i mesi. Se è terminata, puoi invece impostare una data di fine." : "L'operazione si può annullare ripristinando un backup.")
        }
        .onAppear(perform: handleCommand)
        .onChange(of: pendingCommand) { _, _ in handleCommand() }
    }

    private func handleCommand() {
        guard let command = pendingCommand else { return }
        if (command == .newExpense && kind == .expense) || (command == .newIncome && kind == .income) {
            pendingCommand = nil
            editing = EditorItem(transaction: nil)
        }
    }

    // MARK: Riepilogo

    private var summary: some View {
        let monthTotal = store.total(kind, in: month)
        let yearTotal = store.total(kind, year: month)
        let recurringMonthly = store.recurringMonthly(kind)
        let months = Fmt.calendar.lastMonths(6, until: month)
        let average = months.reduce(0) { $0 + store.total(kind, in: $1) } / Double(max(months.count, 1))

        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 16)], spacing: 16) {
            KPICard(title: "Totale \(Fmt.monthYear(month).lowercased())", value: monthTotal, icon: kind.icon, tint: kind.color)
            KPICard(title: "Ricorrenti (stima mensile)", value: recurringMonthly, icon: "repeat", tint: Theme.net,
                    footnote: "\(all.filter(\.isRecurring).count) voci attive")
            KPICard(title: "Media ultimi 6 mesi", value: average, icon: "chart.line.flattrend.xyaxis", tint: Theme.warning)
            KPICard(title: "Totale anno \(Fmt.calendar.component(.year, from: month))", value: yearTotal, icon: "calendar", tint: Theme.savings)
        }
    }

    // MARK: Filtri

    private var filters: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                ForEach(TypeFilter.allCases) { f in
                    FilterChip(title: f.rawValue, color: Theme.net, isSelected: typeFilter == f, namespace: typeNamespace) {
                        withAnimation(Theme.snappy) { typeFilter = f }
                    }
                }
                Spacer()
                Text("\(filtered.count) movimenti")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                    .animation(Theme.snappy, value: filtered.count)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    FilterChip(title: "Tutte le categorie", icon: "square.grid.2x2", color: kind.color, isSelected: categoryFilter == nil, namespace: chipNamespace) {
                        withAnimation(Theme.snappy) { categoryFilter = nil }
                    }
                    ForEach(usedCategories) { cat in
                        FilterChip(title: cat.name, icon: cat.icon, color: cat.color, isSelected: categoryFilter == cat.id, namespace: chipNamespace) {
                            withAnimation(Theme.snappy) { categoryFilter = (categoryFilter == cat.id ? nil : cat.id) }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: Elenco

    private var list: some View {
        VStack(alignment: .leading, spacing: 20) {
            if filtered.isEmpty {
                Card {
                    EmptyStateView(icon: "magnifyingglass", title: "Nessun risultato", message: "Prova a cambiare i filtri o la ricerca.")
                }
            }
            if !recurring.isEmpty {
                section(title: "Ricorrenti", subtitle: "Stima mensile \(Fmt.eur(recurring.reduce(0) { $0 + $1.monthlyEquivalent }))", items: recurring)
            }
            ForEach(oneOffGroups, id: \.month) { group in
                section(
                    title: Fmt.monthYear(group.month),
                    subtitle: Fmt.eur(group.items.reduce(0) { $0 + $1.amount }),
                    items: group.items
                )
            }
        }
        .animation(Theme.snappy, value: filtered.map(\.id))
    }

    private func section(title: String, subtitle: String, items: [Transaction]) -> some View {
        Card(padding: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title).font(.headline)
                    Spacer()
                    Text(subtitle).font(.callout.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)

                ForEach(items) { t in
                    TransactionRow(
                        transaction: t,
                        kind: kind,
                        isHovered: hoveredID == t.id,
                        onEdit: { editing = EditorItem(transaction: t) },
                        onDelete: { pendingDelete = t }
                    )
                    .onHover { inside in
                        withAnimation(.easeOut(duration: 0.12)) {
                            if inside { hoveredID = t.id } else if hoveredID == t.id { hoveredID = nil }
                        }
                    }
                    .onTapGesture(count: 2) { editing = EditorItem(transaction: t) }
                    .contextMenu {
                        Button("Modifica…") { editing = EditorItem(transaction: t) }
                        Button("Duplica") { withAnimation(Theme.snappy) { store.duplicate(t, kind: kind) } }
                        Divider()
                        Button("Elimina", role: .destructive) { pendingDelete = t }
                    }
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.96).combined(with: .opacity),
                        removal: .move(edge: .trailing).combined(with: .opacity)
                    ))
                }
            }
        }
    }
}

// MARK: - Riga

struct TransactionRow: View {
    let transaction: Transaction
    let kind: TransactionKind
    let isHovered: Bool
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let cat = Categories.info(transaction.category, kind: kind)
        HStack(spacing: 12) {
            IconBadge(icon: cat.icon, color: cat.color, size: 34)
                .scaleEffect(isHovered ? 1.08 : 1)
                .rotationEffect(.degrees(isHovered ? -6 : 0))

            VStack(alignment: .leading, spacing: 3) {
                Text(transaction.title.isEmpty ? cat.name : transaction.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(cat.name)
                    if transaction.isRecurring {
                        Label(transaction.recurrence.label, systemImage: "repeat")
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Theme.net.opacity(0.14)))
                            .foregroundStyle(Theme.net)
                    }
                    if !transaction.paymentMethod.isEmpty {
                        Text("· \(transaction.paymentMethod)")
                    }
                    if !transaction.note.isEmpty {
                        Image(systemName: "note.text").help(transaction.note)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            Spacer()

            if isHovered {
                HStack(spacing: 4) {
                    Button(action: onEdit) { Image(systemName: "pencil").frame(width: 26, height: 26) }
                        .help("Modifica")
                    Button(action: onDelete) { Image(systemName: "trash").frame(width: 26, height: 26).foregroundStyle(Theme.expense) }
                        .help("Elimina")
                }
                .buttonStyle(BouncyButtonStyle())
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            VStack(alignment: .trailing, spacing: 3) {
                Text((kind == .expense ? "−" : "+") + Fmt.eur(transaction.amount))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(kind == .expense ? Color.primary : Theme.income)
                Text(dateLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(minWidth: 110, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isHovered ? Theme.subtleFill : Color.clear)
        )
        .contentShape(Rectangle())
    }

    private var dateLabel: String {
        guard transaction.isRecurring else { return Fmt.day(transaction.date) }
        if let next = transaction.nextOccurrence(from: Fmt.calendar.startOfDay(for: Date())) {
            return "Prossima: \(Fmt.day(next))"
        }
        if let end = transaction.endDate { return "Terminata il \(Fmt.day(end))" }
        return "Dal \(Fmt.day(transaction.date))"
    }
}
