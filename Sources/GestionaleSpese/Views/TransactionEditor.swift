import SwiftUI
import AppKit

struct TransactionEditor: View {
    let kind: TransactionKind
    let isNew: Bool
    let onSave: (Transaction) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: Transaction
    @State private var amountText: String
    @State private var shake = 0
    @FocusState private var focusedField: Field?

    enum Field { case title, amount }

    init(kind: TransactionKind, transaction: Transaction?, onSave: @escaping (Transaction) -> Void) {
        self.kind = kind
        self.isNew = transaction == nil
        self.onSave = onSave
        let initial = transaction ?? Transaction(category: kind == .income ? "stipendio" : "spesa")
        _draft = State(initialValue: initial)
        _amountText = State(initialValue: Fmt.editableAmount(initial.amount))
    }

    private var parsedAmount: Double? { Fmt.parseAmount(amountText) }
    private var isValid: Bool { (parsedAmount ?? 0) > 0 }
    private var category: CategoryInfo { Categories.info(draft.category, kind: kind) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            Form {
                Section {
                    TextField("Descrizione", text: $draft.title, prompt: Text(kind == .income ? "Es. Stipendio dicembre" : "Es. Bolletta luce"))
                        .focused($focusedField, equals: .title)
                    HStack {
                        TextField("Importo", text: $amountText, prompt: Text("0,00"))
                            .focused($focusedField, equals: .amount)
                            .font(.title3.monospacedDigit())
                        Text("€").foregroundStyle(.secondary)
                    }
                    .modifier(ShakeEffect(animatableData: CGFloat(shake)))
                }

                Section("Categoria") {
                    CategoryGrid(categories: kind.categories, selection: $draft.category)
                }

                Section("Quando") {
                    Picker("Ricorrenza", selection: $draft.recurrence.animation(Theme.snappy)) {
                        ForEach(Recurrence.allCases) { r in
                            Text(r.label).tag(r)
                        }
                    }
                    DatePicker(draft.isRecurring ? "Prima scadenza" : "Data", selection: $draft.date, displayedComponents: .date)
                    if draft.isRecurring {
                        Toggle("Ha una data di fine", isOn: hasEndDate.animation(Theme.snappy))
                        if draft.endDate != nil {
                            DatePicker("Ultima scadenza", selection: endDateBinding, in: draft.date..., displayedComponents: .date)
                        }
                        if let amount = parsedAmount, amount > 0, draft.recurrence != .monthly {
                            Text("Circa \(Fmt.eur(amount * draft.recurrence.monthlyFactor)) al mese · \(Fmt.eur(amount * draft.recurrence.monthlyFactor * 12)) all'anno")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else if let amount = parsedAmount, amount > 0 {
                            Text("\(Fmt.eur(amount * 12)) all'anno")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Dettagli") {
                    TextField(kind == .income ? "Conto di accredito" : "Metodo di pagamento", text: $draft.paymentMethod,
                              prompt: Text(kind == .income ? "Es. Conto corrente" : "Es. Carta di credito, Bancomat, SDD"))
                    TextField("Note", text: $draft.note, prompt: Text("Facoltative"), axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)

            Divider()
            footer
        }
        .frame(width: 540, height: 680)
        .background(Theme.canvas)
        .onAppear { focusedField = isNew ? .title : nil }
    }

    private var header: some View {
        HStack(spacing: 14) {
            IconBadge(icon: category.icon, color: category.color, size: 46)
                .id(category.id)
                .transition(.scale.combined(with: .opacity))
            VStack(alignment: .leading, spacing: 2) {
                Text(isNew ? "Nuova \(kind.singular)" : "Modifica \(kind.singular)")
                    .font(.title2.weight(.bold))
                Text(category.name)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
            }
            Spacer()
            if let amount = parsedAmount, amount > 0 {
                Text(Fmt.eur(amount))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(kind.color)
                    .contentTransition(.numericText(value: amount))
            }
        }
        .padding(20)
        .animation(Theme.bouncy, value: category.id)
        .animation(Theme.snappy, value: parsedAmount)
    }

    private var footer: some View {
        HStack {
            Button("Annulla") { dismiss() }
                .keyboardShortcut(.cancelAction)
            Spacer()
            Button(isNew ? "Aggiungi" : "Salva") { save() }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .tint(kind.color)
        }
        .padding(16)
    }

    private var hasEndDate: Binding<Bool> {
        Binding(
            get: { draft.endDate != nil },
            set: { on in
                draft.endDate = on ? (draft.endDate ?? Fmt.calendar.date(byAdding: .year, value: 1, to: draft.date)) : nil
            }
        )
    }

    private var endDateBinding: Binding<Date> {
        Binding(
            get: { draft.endDate ?? draft.date },
            set: { draft.endDate = $0 }
        )
    }

    private func save() {
        guard let amount = parsedAmount, amount > 0 else {
            withAnimation(.default) { shake += 1 }
            focusedField = .amount
            NSSound.beep()
            return
        }
        var result = draft
        result.amount = (amount * 100).rounded() / 100
        result.title = result.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if result.title.isEmpty { result.title = category.name }
        if !result.isRecurring { result.endDate = nil }
        onSave(result)
        dismiss()
    }
}

// MARK: - Griglia categorie

struct CategoryGrid: View {
    let categories: [CategoryInfo]
    @Binding var selection: String
    @Namespace private var ns

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
            ForEach(categories) { cat in
                CategoryTile(category: cat, isSelected: selection == cat.id, namespace: ns) {
                    withAnimation(Theme.bouncy) { selection = cat.id }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct CategoryTile: View {
    let category: CategoryInfo
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: category.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.white : category.color)
                    .frame(width: 34, height: 34)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(category.color.gradient)
                                .matchedGeometryEffect(id: "selected", in: namespace)
                        } else {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(category.color.opacity(hovering ? 0.22 : 0.12))
                        }
                    }
                    .scaleEffect(isSelected ? 1.08 : 1)
                Text(category.name)
                    .font(.caption2.weight(isSelected ? .semibold : .regular))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(height: 26, alignment: .top)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(BouncyButtonStyle())
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } }
    }
}

// MARK: - Effetto "no" quando un campo non è valido

struct ShakeEffect: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(animatableData * .pi * 4), y: 0))
    }
}
