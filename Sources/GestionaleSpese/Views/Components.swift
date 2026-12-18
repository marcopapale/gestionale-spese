import SwiftUI

// MARK: - Card

struct Card<Content: View>: View {
    var padding: CGFloat
    var hoverable: Bool
    let content: Content

    @State private var hovering = false

    init(padding: CGFloat = 18, hoverable: Bool = false, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.hoverable = hoverable
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.cardStroke, lineWidth: 1)
            )
            .shadow(color: .black.opacity(hovering ? 0.12 : 0.04), radius: hovering ? 16 : 6, x: 0, y: hovering ? 8 : 2)
            .scaleEffect(hovering ? 1.012 : 1)
            .onHover { inside in
                guard hoverable else { return }
                withAnimation(Theme.snappy) { hovering = inside }
            }
    }
}

struct CardHeader: View {
    let title: String
    var subtitle: String? = nil
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .contentTransition(.opacity)
                }
            }
        }
    }
}

// MARK: - Numeri animati

struct AnimatedAmount: View {
    let value: Double
    var font: Font = .system(size: 28, weight: .bold, design: .rounded)
    var color: Color = .primary
    var signed: Bool = false

    @State private var shown: Double = 0

    var body: some View {
        Text(signed ? Fmt.signedEur(shown) : Fmt.eur(shown))
            .font(font)
            .monospacedDigit()
            .foregroundStyle(color)
            .contentTransition(.numericText(value: shown))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .onAppear {
                withAnimation(.spring(response: 0.9, dampingFraction: 0.9)) { shown = value }
            }
            .onChange(of: value) { _, newValue in
                withAnimation(Theme.snappy) { shown = newValue }
            }
    }
}

// MARK: - KPI

struct KPICard: View {
    let title: String
    let value: Double
    let icon: String
    let tint: Color
    var footnote: String? = nil
    var footnoteColor: Color = .secondary
    var signed: Bool = false

    @State private var bounce = 0

    var body: some View {
        Card(hoverable: true) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    IconBadge(icon: icon, color: tint, size: 32)
                        .symbolEffect(.bounce, value: bounce)
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                AnimatedAmount(value: value, signed: signed)
                if let footnote {
                    Text(footnote)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(footnoteColor)
                        .contentTransition(.numericText())
                }
            }
        }
        .onHover { if $0 { bounce += 1 } }
    }
}

// MARK: - Icone

struct IconBadge: View {
    let icon: String
    let color: Color
    var size: CGFloat = 34

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .fill(color.gradient)
            )
            .shadow(color: color.opacity(0.35), radius: 4, x: 0, y: 2)
    }
}

// MARK: - Selettore mese

struct MonthSwitcher: View {
    @Binding var month: Date

    var isCurrent: Bool { Fmt.calendar.isDate(month, equalTo: Date(), toGranularity: .month) }

    var body: some View {
        HStack(spacing: 6) {
            Button { shift(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 22, height: 22)
            }
            .help("Mese precedente")

            Text(Fmt.monthYear(month))
                .font(.headline)
                .frame(minWidth: 150)
                .contentTransition(.numericText())

            Button { shift(1) } label: {
                Image(systemName: "chevron.right").frame(width: 22, height: 22)
            }
            .help("Mese successivo")

            if !isCurrent {
                Button("Oggi") {
                    withAnimation(Theme.snappy) { month = Date() }
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Theme.savings.opacity(0.15)))
                .foregroundStyle(Theme.savings)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .buttonStyle(BouncyButtonStyle())
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(Theme.card))
        .overlay(Capsule().strokeBorder(Theme.cardStroke))
        .animation(Theme.snappy, value: isCurrent)
    }

    private func shift(_ value: Int) {
        withAnimation(Theme.snappy) {
            month = Fmt.calendar.date(byAdding: .month, value: value, to: month) ?? month
        }
    }
}

// MARK: - Pulsanti

struct BouncyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    let title: String
    let icon: String
    var tint: Color = Theme.savings
    let action: () -> Void

    @State private var hovering = false
    @State private var tapped = 0

    var body: some View {
        Button {
            tapped += 1
            action()
        } label: {
            Label {
                Text(title).fontWeight(.semibold)
            } icon: {
                Image(systemName: icon)
                    .symbolEffect(.bounce, value: tapped)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(.white)
            .background(Capsule().fill(tint.gradient))
            .shadow(color: tint.opacity(hovering ? 0.5 : 0.25), radius: hovering ? 10 : 4, x: 0, y: hovering ? 4 : 2)
            .scaleEffect(hovering ? 1.04 : 1)
        }
        .buttonStyle(BouncyButtonStyle())
        .onHover { h in withAnimation(Theme.snappy) { hovering = h } }
    }
}

// MARK: - Intestazione di pagina

struct PageHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    let trailing: Trailing

    init(title: String, subtitle: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            trailing
        }
    }
}

// MARK: - Barra di avanzamento

struct ProgressCapsule: View {
    let progress: Double
    let color: Color
    var height: CGFloat = 8

    @State private var shown: Double = 0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.subtleFill)
                Capsule()
                    .fill(color.gradient)
                    .frame(width: max(height, geo.size.width * min(shown, 1)))
                    .opacity(shown > 0 ? 1 : 0)
            }
        }
        .frame(height: height)
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.8).delay(0.1)) { shown = progress }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(Theme.snappy) { shown = newValue }
        }
    }
}

// MARK: - Stato vuoto

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    @State private var appeared = 0

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Theme.accentGradient)
                // Un solo rimbalzo all'apertura: un effetto continuo terrebbe la CPU sempre occupata.
                .symbolEffect(.bounce, value: appeared)
                .onAppear { appeared += 1 }
            Text(title).font(.title3.weight(.semibold))
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            if let actionTitle, let action {
                PrimaryButton(title: actionTitle, icon: "plus", action: action)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

// MARK: - Toast

struct ToastView: View {
    let toast: Toast

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: toast.icon)
                .foregroundStyle(toast.isError ? Theme.expense : Theme.income)
                .symbolEffect(.bounce, value: toast.id)
            Text(toast.text)
                .font(.callout.weight(.medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.cardStroke))
        .shadow(color: .black.opacity(0.15), radius: 12, x: 0, y: 6)
    }
}

// MARK: - Legenda

struct LegendDot: View {
    let label: String
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Chip di filtro

struct FilterChip: View {
    let title: String
    var icon: String? = nil
    let color: Color
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.caption) }
                Text(title).font(.callout.weight(.medium))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .background {
                if isSelected {
                    Capsule()
                        .fill(color.gradient)
                        .matchedGeometryEffect(id: "chip", in: namespace)
                } else {
                    Capsule().fill(hovering ? Color.primary.opacity(0.1) : Theme.subtleFill)
                }
            }
        }
        .buttonStyle(BouncyButtonStyle())
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hovering = h } }
    }
}
