import SwiftUI

enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case dashboard, incomes, expenses, budget, savings, data, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Dashboard"
        case .incomes: return "Entrate"
        case .expenses: return "Spese"
        case .budget: return "Budget"
        case .savings: return "Risparmi"
        case .data: return "Dati e backup"
        case .settings: return "Impostazioni"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2.fill"
        case .incomes: return "arrow.down.left.circle.fill"
        case .expenses: return "arrow.up.right.circle.fill"
        case .budget: return "gauge.with.dots.needle.67percent"
        case .savings: return "banknote.fill"
        case .data: return "externaldrive.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var tint: Color {
        switch self {
        case .dashboard: return Theme.net
        case .incomes: return Theme.income
        case .expenses: return Theme.expense
        case .budget: return Theme.warning
        case .savings: return Theme.savings
        case .data, .settings: return .gray
        }
    }
}

struct ContentView: View {
    @Environment(DataStore.self) private var store
    @State private var selection: AppSection? = .dashboard
    @State private var pendingCommand: AppCommand?

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            ZStack {
                Theme.canvas.ignoresSafeArea()
                detail
                    .id(selection)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .offset(y: 12)),
                        removal: .opacity
                    ))
            }
            .animation(.easeOut(duration: 0.22), value: selection)
        }
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                ToastView(toast: toast)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.9)))
                    .id(toast.id)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AppCommands.notification)) { note in
            guard let raw = note.object as? String, let command = AppCommand(rawValue: raw) else { return }
            switch command {
            case .newExpense: selection = .expenses
            case .newIncome: selection = .incomes
            case .newAsset: selection = .savings
            }
            pendingCommand = command
        }
        .onChange(of: store.data.settings.appearance, initial: true) { _, appearance in
            appearance.apply()
        }
    }

    private var sidebar: some View {
        List(selection: $selection) {
            Section("Panoramica") {
                row(.dashboard)
            }
            Section("Movimenti") {
                row(.incomes)
                row(.expenses)
                row(.budget)
            }
            Section("Patrimonio") {
                row(.savings)
            }
            Section("Gestione") {
                row(.data)
                row(.settings)
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 210, ideal: 230, max: 280)
        .safeAreaInset(edge: .bottom) {
            SidebarWorthCard()
                .padding(12)
        }
    }

    private func row(_ section: AppSection) -> some View {
        SidebarRow(section: section, isSelected: selection == section)
            .tag(section)
    }

    @ViewBuilder
    private var detail: some View {
        switch selection ?? .dashboard {
        case .dashboard: DashboardView(selection: $selection)
        case .incomes: TransactionsView(kind: .income, pendingCommand: $pendingCommand)
        case .expenses: TransactionsView(kind: .expense, pendingCommand: $pendingCommand)
        case .budget: BudgetView()
        case .savings: SavingsView(pendingCommand: $pendingCommand)
        case .data: DataBackupView()
        case .settings: SettingsView()
        }
    }
}

private struct SidebarRow: View {
    let section: AppSection
    let isSelected: Bool
    @State private var bounce = 0

    var body: some View {
        Label {
            Text(section.title)
        } icon: {
            Image(systemName: section.icon)
                .foregroundStyle(section.tint)
                .symbolEffect(.bounce, value: bounce)
        }
        .padding(.vertical, 2)
        .onChange(of: isSelected) { _, selected in
            if selected { bounce += 1 }
        }
    }
}

private struct SidebarWorthCard: View {
    @Environment(DataStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Patrimonio netto")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))
            Text(Fmt.eur(store.netWorth, decimals: false))
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .contentTransition(.numericText(value: store.netWorth))
                .animation(Theme.snappy, value: store.netWorth)
            let change = store.netWorthChange30d
            if change != 0 {
                Label(Fmt.signedEur(change) + " in 30 gg", systemImage: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.accentGradient)
        )
        .shadow(color: Theme.savings.opacity(0.35), radius: 8, x: 0, y: 4)
    }
}
