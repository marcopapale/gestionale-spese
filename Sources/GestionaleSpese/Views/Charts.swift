import SwiftUI
import Charts

// MARK: - Flusso di cassa (entrate vs spese, 12 mesi)

struct CashFlowChart: View {
    let flows: [MonthFlow]

    @State private var selectedDate: Date?
    @State private var appeared = false

    private var selected: MonthFlow? {
        guard let selectedDate else { return nil }
        return flows.first { Fmt.calendar.isDate($0.month, equalTo: selectedDate, toGranularity: .month) }
    }

    private var averageNet: Double {
        guard !flows.isEmpty else { return 0 }
        return flows.reduce(0) { $0 + $1.net } / Double(flows.count)
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    CardHeader(
                        title: "Flusso di cassa",
                        subtitle: selected.map { Fmt.monthYear($0.month) } ?? "Ultimi 12 mesi · risparmio medio \(Fmt.eur(averageNet, decimals: false))/mese",
                        icon: "chart.bar.xaxis"
                    )
                    Spacer()
                    HStack(spacing: 12) {
                        LegendDot(label: "Entrate", color: Theme.income)
                        LegendDot(label: "Spese", color: Theme.expense)
                        LegendDot(label: "Netto", color: Theme.net)
                    }
                }

                Chart {
                    ForEach(flows) { flow in
                        BarMark(
                            x: .value("Mese", flow.month, unit: .month),
                            y: .value("Importo", appeared ? flow.income : 0)
                        )
                        .foregroundStyle(by: .value("Tipo", "Entrate"))
                        .position(by: .value("Tipo", "Entrate"))
                        .cornerRadius(5)
                        .opacity(isDimmed(flow) ? 0.3 : 1)

                        BarMark(
                            x: .value("Mese", flow.month, unit: .month),
                            y: .value("Importo", appeared ? flow.expense : 0)
                        )
                        .foregroundStyle(by: .value("Tipo", "Spese"))
                        .position(by: .value("Tipo", "Spese"))
                        .cornerRadius(5)
                        .opacity(isDimmed(flow) ? 0.3 : 1)
                    }

                    ForEach(flows) { flow in
                        LineMark(
                            x: .value("Mese", flow.month, unit: .month),
                            y: .value("Netto", appeared ? flow.net : 0),
                            series: .value("Serie", "Netto")
                        )
                        .foregroundStyle(Theme.net)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.catmullRom)
                        .symbol {
                            Circle()
                                .fill(Theme.net)
                                .frame(width: 7, height: 7)
                        }
                    }

                    if let selected {
                        RuleMark(x: .value("Mese", selected.month, unit: .month))
                            .foregroundStyle(Color.primary.opacity(0.08))
                            .lineStyle(StrokeStyle(lineWidth: 40))
                            .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                FlowTooltip(flow: selected)
                            }
                    }
                }
                .chartForegroundStyleScale([
                    "Entrate": Theme.income.gradient,
                    "Spese": Theme.expense.gradient,
                ])
                .chartLegend(.hidden)
                .chartXSelection(value: $selectedDate)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated), centered: true)
                    }
                }
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                        AxisValueLabel {
                            if let v = value.as(Double.self) { Text(Fmt.compact(v)) }
                        }
                    }
                }
                .frame(height: 270)
                .animation(.easeOut(duration: 0.2), value: selectedDate)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.85).delay(0.05)) { appeared = true }
        }
    }

    private func isDimmed(_ flow: MonthFlow) -> Bool {
        guard let selected else { return false }
        return selected.id != flow.id
    }
}

private struct FlowTooltip: View {
    let flow: MonthFlow

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Fmt.monthYear(flow.month)).font(.caption.weight(.semibold))
            row("Entrate", flow.income, Theme.income)
            row("Spese", flow.expense, Theme.expense)
            Divider()
            row("Netto", flow.net, flow.net >= 0 ? Theme.income : Theme.expense)
        }
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.cardStroke))
        .shadow(color: .black.opacity(0.12), radius: 8, x: 0, y: 4)
    }

    private func row(_ label: String, _ value: Double, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label).font(.caption).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(Fmt.eur(value)).font(.caption.weight(.semibold)).monospacedDigit()
        }
    }
}

// MARK: - Ciambella per categoria

struct CategoryDonut: View {
    let title: String
    let slices: [CategorySlice]
    var emptyMessage: String = "Nessun movimento in questo mese"

    @State private var selectedAngle: Double?
    @State private var hoveredID: String?
    @State private var appeared = false

    private var total: Double { slices.reduce(0) { $0 + $1.amount } }

    private var selectedFromChart: CategorySlice? {
        guard let selectedAngle else { return nil }
        var acc = 0.0
        for slice in slices {
            acc += slice.amount
            if selectedAngle <= acc { return slice }
        }
        return nil
    }

    private var highlighted: CategorySlice? {
        if let s = selectedFromChart { return s }
        if let hoveredID { return slices.first { $0.id == hoveredID } }
        return nil
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                CardHeader(title: title, icon: "chart.pie.fill")

                if slices.isEmpty {
                    Text(emptyMessage)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 200)
                } else {
                    Chart(slices) { slice in
                        SectorMark(
                            angle: .value("Importo", slice.amount),
                            innerRadius: .ratio(0.64),
                            outerRadius: .ratio(highlighted?.id == slice.id ? 1.0 : 0.9),
                            angularInset: 1.5
                        )
                        .cornerRadius(5)
                        .foregroundStyle(slice.category.color.gradient)
                        .opacity(highlighted == nil || highlighted?.id == slice.id ? 1 : 0.35)
                    }
                    .chartAngleSelection(value: $selectedAngle)
                    .chartBackground { proxy in
                        GeometryReader { geo in
                            if let anchor = proxy.plotFrame {
                                let frame = geo[anchor]
                                VStack(spacing: 2) {
                                    if let h = highlighted {
                                        Image(systemName: h.category.icon)
                                            .foregroundStyle(h.category.color)
                                            .font(.title3)
                                        Text(h.category.name)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                        Text(Fmt.eur(h.amount, decimals: false))
                                            .font(.system(.title3, design: .rounded).weight(.bold))
                                        Text(Fmt.percent(h.amount / max(total, 1)))
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(h.category.color)
                                    } else {
                                        Text("Totale")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text(Fmt.eur(total, decimals: false))
                                            .font(.system(.title2, design: .rounded).weight(.bold))
                                            .monospacedDigit()
                                    }
                                }
                                .frame(width: frame.width * 0.55)
                                .position(x: frame.midX, y: frame.midY)
                                .animation(Theme.snappy, value: highlighted?.id)
                            }
                        }
                    }
                    .frame(height: 220)
                    .scaleEffect(appeared ? 1 : 0.6)
                    .opacity(appeared ? 1 : 0)
                    .rotationEffect(.degrees(appeared ? 0 : -40))
                    .animation(Theme.snappy, value: highlighted?.id)

                    VStack(spacing: 4) {
                        ForEach(slices.prefix(6)) { slice in
                            legendRow(slice)
                        }
                    }
                }
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.75).delay(0.1)) { appeared = true }
        }
    }

    private func legendRow(_ slice: CategorySlice) -> some View {
        HStack(spacing: 8) {
            Image(systemName: slice.category.icon)
                .font(.caption)
                .foregroundStyle(slice.category.color)
                .frame(width: 18)
            Text(slice.category.name)
                .font(.callout)
                .lineLimit(1)
            Spacer()
            Text(Fmt.percent(slice.amount / max(total, 1)))
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Text(Fmt.eur(slice.amount, decimals: false))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .frame(minWidth: 70, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(highlighted?.id == slice.id ? slice.category.color.opacity(0.12) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { inside in
            withAnimation(Theme.snappy) { hoveredID = inside ? slice.id : (hoveredID == slice.id ? nil : hoveredID) }
        }
    }
}

// MARK: - Andamento del patrimonio

struct WorthChart: View {
    let points: [WorthPoint]
    var title: String = "Andamento del patrimonio"
    var color: Color = Theme.savings
    var height: CGFloat = 220

    @State private var selectedDate: Date?
    @State private var appeared = false

    private var selected: WorthPoint? {
        guard let selectedDate, !points.isEmpty else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    private var change: Double? {
        guard let first = points.first, let last = points.last, first.value != 0 else { return nil }
        return (last.value - first.value) / first.value
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    CardHeader(
                        title: title,
                        subtitle: selected.map { "\(Fmt.monthYear($0.date)) · \(Fmt.eur($0.value))" } ?? "Ultimi 12 mesi",
                        icon: "chart.xyaxis.line"
                    )
                    Spacer()
                    if let change {
                        Label(Fmt.percent(change, signed: true), systemImage: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .foregroundStyle(change >= 0 ? Theme.income : Theme.expense)
                            .background(Capsule().fill((change >= 0 ? Theme.income : Theme.expense).opacity(0.14)))
                    }
                }

                if points.count < 2 {
                    Text("Aggiungi le tue voci di risparmio e aggiorna i valori nel tempo per vedere l'andamento.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: height * 0.6)
                } else {
                    Chart {
                        ForEach(points) { p in
                            AreaMark(
                                x: .value("Data", p.date),
                                y: .value("Valore", appeared ? p.value : 0)
                            )
                            .foregroundStyle(
                                LinearGradient(colors: [color.opacity(0.35), color.opacity(0.02)], startPoint: .top, endPoint: .bottom)
                            )
                            .interpolationMethod(.catmullRom)

                            LineMark(
                                x: .value("Data", p.date),
                                y: .value("Valore", appeared ? p.value : 0)
                            )
                            .foregroundStyle(color)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .interpolationMethod(.catmullRom)
                        }
                        if let selected {
                            RuleMark(x: .value("Data", selected.date))
                                .foregroundStyle(color.opacity(0.3))
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            PointMark(
                                x: .value("Data", selected.date),
                                y: .value("Valore", selected.value)
                            )
                            .symbolSize(120)
                            .foregroundStyle(color)
                            .annotation(position: .top, spacing: 8, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                Text(Fmt.eur(selected.value, decimals: false))
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(.regularMaterial, in: Capsule())
                            }
                        }
                    }
                    .chartXSelection(value: $selectedDate)
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .month, count: 2)) { _ in
                            AxisValueLabel(format: .dateTime.month(.abbreviated))
                        }
                    }
                    .chartYAxis {
                        AxisMarks { value in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                            AxisValueLabel {
                                if let v = value.as(Double.self) { Text(Fmt.compact(v)) }
                            }
                        }
                    }
                    .frame(height: height)
                }
            }
        }
        .onAppear {
            withAnimation(.spring(response: 1.0, dampingFraction: 0.85).delay(0.1)) { appeared = true }
        }
    }
}

// MARK: - Barre mensili per categoria (pagine Entrate e Spese)

struct CategoryHistoryChart: View {
    let kind: TransactionKind
    let items: [CategoryMonthAmount]

    @State private var selectedDate: Date?
    @State private var appeared = false

    private var categories: [CategoryInfo] {
        var seen = Set<String>()
        return items.compactMap { seen.insert($0.category.id).inserted ? $0.category : nil }
    }

    private var selectedTotal: (month: Date, total: Double)? {
        guard let selectedDate else { return nil }
        let month = Fmt.calendar.startOfMonth(selectedDate)
        let total = items.filter { Fmt.calendar.isDate($0.month, equalTo: month, toGranularity: .month) }.reduce(0) { $0 + $1.amount }
        return (month, total)
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(
                    title: kind == .income ? "Entrate per mese" : "Spese per mese",
                    subtitle: selectedTotal.map { "\(Fmt.monthYear($0.month)) · \(Fmt.eur($0.total))" } ?? "Passa sopra le barre per i dettagli",
                    icon: "chart.bar.fill"
                )
                Chart(items) { item in
                    BarMark(
                        x: .value("Mese", item.month, unit: .month),
                        y: .value("Importo", appeared ? item.amount : 0)
                    )
                    .foregroundStyle(by: .value("Categoria", item.category.name))
                    .cornerRadius(3)
                    .opacity(dim(item) ? 0.3 : 1)
                }
                .chartForegroundStyleScale(
                    domain: categories.map(\.name),
                    range: categories.map(\.color)
                )
                .chartLegend(position: .bottom, alignment: .leading, spacing: 10)
                .chartXSelection(value: $selectedDate)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated), centered: true)
                    }
                }
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                        AxisValueLabel {
                            if let v = value.as(Double.self) { Text(Fmt.compact(v)) }
                        }
                    }
                }
                .frame(height: 240)
                .animation(.easeOut(duration: 0.2), value: selectedDate)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.85).delay(0.05)) { appeared = true }
        }
    }

    private func dim(_ item: CategoryMonthAmount) -> Bool {
        guard let selectedDate else { return false }
        return !Fmt.calendar.isDate(item.month, equalTo: selectedDate, toGranularity: .month)
    }
}

// MARK: - Mini grafico per le card

struct Sparkline: View {
    let values: [Double]
    let color: Color

    var body: some View {
        Chart {
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                AreaMark(x: .value("i", index), y: .value("v", value))
                    .foregroundStyle(LinearGradient(colors: [color.opacity(0.3), color.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("i", index), y: .value("v", value))
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                    .interpolationMethod(.catmullRom)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartYScale(domain: .automatic(includesZero: false))
    }
}
