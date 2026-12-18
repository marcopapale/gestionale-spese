import SwiftUI
import AppKit
import Charts

struct SavingsView: View {
    @Binding var pendingCommand: AppCommand?

    @Environment(DataStore.self) private var store
    @State private var groupFilter: AssetGroup?
    @State private var editingAsset: AssetEditorItem?
    @State private var detailAssetID: UUID?
    @Namespace private var chipNamespace

    struct AssetEditorItem: Identifiable {
        let id = UUID()
        let asset: Asset?
    }

    private var assets: [Asset] {
        store.data.assets
            .filter { groupFilter == nil || $0.kind.group == groupFilter }
            .sorted { $0.currentValue > $1.currentValue }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageHeader(title: "Risparmi", subtitle: "Liquidità e investimenti, tutto in un colpo d'occhio") {
                    PrimaryButton(title: "Nuova voce", icon: "plus", tint: Theme.savings) {
                        editingAsset = AssetEditorItem(asset: nil)
                    }
                }

                if store.data.assets.isEmpty {
                    Card {
                        EmptyStateView(
                            icon: "banknote",
                            title: "Nessun risparmio registrato",
                            message: "Aggiungi il saldo dei tuoi conti, i depositi, le crypto, le azioni e gli ETF. Aggiorna il valore ogni tanto per vedere crescere il patrimonio.",
                            actionTitle: "Aggiungi la prima voce"
                        ) {
                            editingAsset = AssetEditorItem(asset: nil)
                        }
                    }
                } else {
                    kpis
                    HStack(alignment: .top, spacing: 20) {
                        WorthChart(points: store.netWorthHistory(), height: 240)
                        AllocationDonut(items: store.allocation())
                            .frame(width: 340)
                    }
                    filters
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 16)], spacing: 16) {
                        ForEach(assets) { asset in
                            AssetCard(asset: asset)
                                .onTapGesture { detailAssetID = asset.id }
                                .contextMenu {
                                    Button("Apri dettagli") { detailAssetID = asset.id }
                                    Button("Modifica…") { editingAsset = AssetEditorItem(asset: asset) }
                                    Divider()
                                    Button("Elimina", role: .destructive) {
                                        withAnimation(Theme.snappy) { store.delete(asset) }
                                    }
                                }
                                .transition(.scale(scale: 0.9).combined(with: .opacity))
                        }
                    }
                    .animation(Theme.snappy, value: assets.map(\.id))
                }
            }
            .padding(28)
        }
        .sheet(item: $editingAsset) { item in
            AssetEditor(asset: item.asset) { saved in
                withAnimation(Theme.snappy) { store.upsert(saved) }
            }
        }
        .sheet(isPresented: Binding(get: { detailAssetID != nil }, set: { if !$0 { detailAssetID = nil } })) {
            if let id = detailAssetID {
                AssetDetailView(assetID: id) { asset in
                    detailAssetID = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        editingAsset = AssetEditorItem(asset: asset)
                    }
                }
            }
        }
        .onAppear(perform: handleCommand)
        .onChange(of: pendingCommand) { _, _ in handleCommand() }
    }

    private func handleCommand() {
        if pendingCommand == .newAsset {
            pendingCommand = nil
            editingAsset = AssetEditorItem(asset: nil)
        }
    }

    private var kpis: some View {
        let gain = store.totalGain
        let invested = store.data.assets.compactMap(\.invested).reduce(0, +)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 16)], spacing: 16) {
            KPICard(title: "Patrimonio totale", value: store.netWorth, icon: "sum", tint: Theme.savings,
                    footnote: store.netWorthChange30d != 0 ? "\(Fmt.signedEur(store.netWorthChange30d)) negli ultimi 30 giorni" : nil,
                    footnoteColor: store.netWorthChange30d >= 0 ? Theme.income : Theme.expense)
            KPICard(title: "Liquidità", value: store.netWorth(group: .liquidity), icon: "building.columns.fill", tint: Color(red: 0.30, green: 0.72, blue: 0.95),
                    footnote: store.netWorth > 0 ? "\(Fmt.percent(store.netWorth(group: .liquidity) / store.netWorth)) del totale" : nil)
            KPICard(title: "Investimenti", value: store.netWorth(group: .investment), icon: "chart.line.uptrend.xyaxis", tint: Theme.net,
                    footnote: store.netWorth > 0 ? "\(Fmt.percent(store.netWorth(group: .investment) / store.netWorth)) del totale" : nil)
            KPICard(title: "Guadagno / perdita", value: gain ?? 0, icon: (gain ?? 0) >= 0 ? "arrow.up.forward" : "arrow.down.forward",
                    tint: (gain ?? 0) >= 0 ? Theme.income : Theme.expense,
                    footnote: invested > 0 ? "\(Fmt.percent((gain ?? 0) / invested, signed: true)) su \(Fmt.eur(invested, decimals: false)) investiti" : "Indica il capitale investito per vederlo",
                    signed: true)
        }
    }

    private var filters: some View {
        HStack(spacing: 6) {
            FilterChip(title: "Tutto", icon: "square.grid.2x2", color: Theme.savings, isSelected: groupFilter == nil, namespace: chipNamespace) {
                withAnimation(Theme.snappy) { groupFilter = nil }
            }
            ForEach(AssetGroup.allCases) { g in
                FilterChip(title: g.title, icon: g == .liquidity ? "building.columns" : "chart.line.uptrend.xyaxis",
                           color: g == .liquidity ? Color(red: 0.30, green: 0.72, blue: 0.95) : Theme.net,
                           isSelected: groupFilter == g, namespace: chipNamespace) {
                    withAnimation(Theme.snappy) { groupFilter = g }
                }
            }
            Spacer()
        }
    }
}

// MARK: - Card della singola voce

private struct AssetCard: View {
    let asset: Asset

    var body: some View {
        Card(hoverable: true) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    IconBadge(icon: asset.kind.icon, color: asset.kind.color, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(asset.name).font(.headline).lineLimit(1)
                        Text([asset.kind.name, asset.institution].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if !asset.ticker.isEmpty {
                        Text(asset.ticker.uppercased())
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(asset.kind.color.opacity(0.15)))
                            .foregroundStyle(asset.kind.color)
                    }
                }
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        AnimatedAmount(value: asset.currentValue, font: .system(size: 24, weight: .bold, design: .rounded))
                        if let pct = asset.gainPercent, let gain = asset.gain {
                            Label("\(Fmt.signedEur(gain)) (\(Fmt.percent(pct, signed: true)))", systemImage: gain >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(gain >= 0 ? Theme.income : Theme.expense)
                        } else if let last = asset.lastUpdate {
                            Text("Aggiornato il \(Fmt.day(last))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if asset.valuations.count > 1 {
                        Sparkline(values: asset.sortedValuations.suffix(12).map(\.value), color: asset.kind.color)
                            .frame(width: 110, height: 44)
                    }
                }
            }
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Allocazione

private struct AllocationDonut: View {
    let items: [(kind: AssetKind, value: Double)]

    var body: some View {
        let slices = items.map { item in
            CategorySlice(
                category: CategoryInfo(id: item.kind.rawValue, name: item.kind.name, icon: item.kind.icon, color: item.kind.color),
                amount: item.value
            )
        }
        CategoryDonut(title: "Come sono distribuiti", slices: slices, emptyMessage: "Nessun valore")
    }
}

// MARK: - Dettaglio voce

struct AssetDetailView: View {
    let assetID: UUID
    let onEdit: (Asset) -> Void

    @Environment(DataStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var newValueText = ""
    @State private var newDate = Date()
    @State private var confirmDelete = false
    @State private var added = 0

    var body: some View {
        if let asset = store.asset(assetID) {
            content(asset)
        } else {
            Color.clear.onAppear { dismiss() }
        }
    }

    private func content(_ asset: Asset) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                IconBadge(icon: asset.kind.icon, color: asset.kind.color, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(asset.name).font(.title2.weight(.bold))
                    Text([asset.kind.name, asset.institution, asset.ticker.uppercased()].filter { !$0.isEmpty }.joined(separator: " · "))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                AnimatedAmount(value: asset.currentValue, color: asset.kind.color)
            }
            .padding(20)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    infoRow(asset)

                    WorthChart(
                        points: asset.sortedValuations.map { WorthPoint(date: $0.date, value: $0.value) },
                        title: "Storico del valore",
                        color: asset.kind.color,
                        height: 180
                    )

                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            CardHeader(title: "Aggiorna il valore", subtitle: "Inserisci il saldo o il controvalore attuale", icon: "plus.circle")
                            HStack {
                                TextField("Nuovo valore", text: $newValueText, prompt: Text(Fmt.editableAmount(asset.currentValue)))
                                    .textFieldStyle(.roundedBorder)
                                    .monospacedDigit()
                                    .onSubmit { addValuation(asset) }
                                Text("€").foregroundStyle(.secondary)
                                DatePicker("", selection: $newDate, displayedComponents: .date)
                                    .labelsHidden()
                                    .frame(width: 130)
                                Button {
                                    addValuation(asset)
                                } label: {
                                    Label("Aggiungi", systemImage: "checkmark")
                                        .symbolEffect(.bounce, value: added)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(asset.kind.color)
                                .disabled(Fmt.parseAmount(newValueText) == nil)
                            }
                        }
                    }

                    Card(padding: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Rilevazioni").font(.headline).padding(8)
                            ForEach(asset.sortedValuations.reversed()) { v in
                                HStack {
                                    Text(Fmt.day(v.date))
                                    Spacer()
                                    Text(Fmt.eur(v.value)).monospacedDigit().fontWeight(.medium)
                                    Button {
                                        withAnimation(Theme.snappy) { store.deleteValuation(v.id, from: asset.id) }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                                    }
                                    .buttonStyle(BouncyButtonStyle())
                                    .help("Elimina rilevazione")
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(Theme.canvas)

            Divider()
            HStack {
                Button("Elimina voce", role: .destructive) { confirmDelete = true }
                Spacer()
                Button("Modifica…") { onEdit(asset) }
                Button("Chiudi") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 620, height: 720)
        .confirmationDialog("Eliminare \"\(asset.name)\"?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Elimina", role: .destructive) {
                store.delete(asset)
                dismiss()
            }
        } message: {
            Text("Verrà rimosso anche lo storico dei valori.")
        }
    }

    private func infoRow(_ asset: Asset) -> some View {
        HStack(spacing: 12) {
            if let q = asset.quantity {
                info("Quantità", Fmt.number(q) + (asset.ticker.isEmpty ? "" : " \(asset.ticker.uppercased())"))
                if q > 0 {
                    info("Prezzo unitario", Fmt.eur(asset.currentValue / q))
                }
            }
            if let invested = asset.invested {
                info("Capitale investito", Fmt.eur(invested))
            }
            if let gain = asset.gain, let pct = asset.gainPercent {
                info("Rendimento", "\(Fmt.signedEur(gain)) (\(Fmt.percent(pct, signed: true)))", color: gain >= 0 ? Theme.income : Theme.expense)
            }
            if !asset.note.isEmpty {
                info("Note", asset.note)
            }
        }
    }

    private func info(_ label: String, _ value: String, color: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.callout.weight(.semibold)).foregroundStyle(color).monospacedDigit()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.cardStroke))
    }

    private func addValuation(_ asset: Asset) {
        guard let value = Fmt.parseAmount(newValueText) else { return }
        withAnimation(Theme.snappy) {
            store.addValuation(to: asset.id, value: value, date: newDate)
        }
        added += 1
        newValueText = ""
        newDate = Date()
    }
}

// MARK: - Editor voce

struct AssetEditor: View {
    let isNew: Bool
    let onSave: (Asset) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: Asset
    @State private var valueText: String
    @State private var investedText: String
    @State private var quantityText: String
    @State private var valueDate = Date()
    @State private var shake = 0
    @Namespace private var ns

    init(asset: Asset?, onSave: @escaping (Asset) -> Void) {
        self.isNew = asset == nil
        self.onSave = onSave
        let a = asset ?? Asset()
        _draft = State(initialValue: a)
        _valueText = State(initialValue: asset == nil ? "" : Fmt.editableAmount(a.currentValue))
        _investedText = State(initialValue: a.invested.map { Fmt.editableAmount($0) } ?? "")
        _quantityText = State(initialValue: Fmt.editableNumber(a.quantity))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                IconBadge(icon: draft.kind.icon, color: draft.kind.color, size: 46)
                    .id(draft.kind)
                    .transition(.scale.combined(with: .opacity))
                VStack(alignment: .leading, spacing: 2) {
                    Text(isNew ? "Nuova voce di risparmio" : "Modifica voce").font(.title2.weight(.bold))
                    Text(draft.kind.name).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(20)
            .animation(Theme.bouncy, value: draft.kind)

            Divider()

            Form {
                Section("Tipo") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
                        ForEach(AssetKind.allCases) { kind in
                            Button {
                                withAnimation(Theme.bouncy) { draft.kind = kind }
                            } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: kind.icon)
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundStyle(draft.kind == kind ? Color.white : kind.color)
                                        .frame(width: 34, height: 34)
                                        .background {
                                            if draft.kind == kind {
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .fill(kind.color.gradient)
                                                    .matchedGeometryEffect(id: "kind", in: ns)
                                            } else {
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .fill(kind.color.opacity(0.12))
                                            }
                                        }
                                    Text(kind.name)
                                        .font(.caption2)
                                        .multilineTextAlignment(.center)
                                        .lineLimit(2)
                                        .frame(height: 26, alignment: .top)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(BouncyButtonStyle())
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Informazioni") {
                    TextField("Nome", text: $draft.name, prompt: Text("Es. Conto Fineco, Bitcoin, ETF S&P 500"))
                    TextField("Banca / piattaforma", text: $draft.institution, prompt: Text("Facoltativo"))
                    if draft.kind.hasTicker {
                        TextField("Simbolo", text: $draft.ticker, prompt: Text("Es. BTC, AAPL, VWCE"))
                        TextField("Quantità", text: $quantityText, prompt: Text("Facoltativa"))
                    }
                }

                Section(isNew ? "Valore" : "Valori") {
                    if isNew {
                        HStack {
                            TextField("Valore attuale", text: $valueText, prompt: Text("0,00"))
                                .font(.title3.monospacedDigit())
                            Text("€").foregroundStyle(.secondary)
                        }
                        .modifier(ShakeEffect(animatableData: CGFloat(shake)))
                        DatePicker("Alla data", selection: $valueDate, displayedComponents: .date)
                    } else {
                        Text("Per aggiornare il valore usa “Aggiorna il valore” nella scheda di dettaglio: così mantieni lo storico.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if draft.kind.group == .investment {
                        HStack {
                            TextField("Capitale investito", text: $investedText, prompt: Text("Facoltativo, per calcolare il rendimento"))
                            Text("€").foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Note") {
                    TextField("Note", text: $draft.note, prompt: Text("Facoltative"), axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)

            Divider()
            HStack {
                Button("Annulla") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(isNew ? "Aggiungi" : "Salva") { save() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .tint(draft.kind.color)
            }
            .padding(16)
        }
        .frame(width: 560, height: 720)
        .background(Theme.canvas)
    }

    private func save() {
        var result = draft
        result.name = result.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if result.name.isEmpty { result.name = result.kind.name }
        result.invested = Fmt.parseAmount(investedText)
        result.quantity = result.kind.hasTicker ? Fmt.parseAmount(quantityText) : nil
        if !result.kind.hasTicker { result.ticker = "" }
        if isNew {
            guard let value = Fmt.parseAmount(valueText) else {
                withAnimation(.default) { shake += 1 }
                NSSound.beep()
                return
            }
            result.valuations = [Valuation(date: valueDate, value: value)]
        }
        onSave(result)
        dismiss()
    }
}
