import SwiftUI
import AppKit

enum Theme {
    static let income = Color(red: 0.16, green: 0.74, blue: 0.52)
    static let expense = Color(red: 0.96, green: 0.36, blue: 0.42)
    static let savings = Color(red: 0.33, green: 0.50, blue: 0.98)
    static let net = Color(red: 0.62, green: 0.42, blue: 0.98)
    static let warning = Color(red: 0.98, green: 0.66, blue: 0.18)

    static let accentGradient = LinearGradient(
        colors: [Color(red: 0.36, green: 0.45, blue: 1.0), Color(red: 0.70, green: 0.40, blue: 0.98)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    /// Sfondo delle pagine.
    static let canvas = Color.adaptive(
        light: NSColor(srgbRed: 0.955, green: 0.960, blue: 0.975, alpha: 1),
        dark: NSColor(srgbRed: 0.075, green: 0.080, blue: 0.095, alpha: 1)
    )

    /// Sfondo delle card.
    static let card = Color.adaptive(
        light: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1),
        dark: NSColor(srgbRed: 0.125, green: 0.130, blue: 0.150, alpha: 1)
    )

    static let cardStroke = Color.adaptive(
        light: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.06),
        dark: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.07)
    )

    static let subtleFill = Color.adaptive(
        light: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.045),
        dark: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.06)
    )

    static let snappy = Animation.spring(response: 0.35, dampingFraction: 0.78)
    static let bouncy = Animation.spring(response: 0.4, dampingFraction: 0.62)
}

extension AppAppearance {
    /// Si applica all'intera app (finestre, fogli e pannelli); con `nil` segue il Mac.
    @MainActor
    func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

extension Color {
    static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }
}
