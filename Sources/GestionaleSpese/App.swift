import SwiftUI
import AppKit

@main
struct GestionaleSpeseApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = DataStore.shared

    var body: some Scene {
        WindowGroup("Gestionale Spese") {
            ContentView()
                .environment(store)
                .environment(\.locale, Fmt.locale)
                .frame(minWidth: 1080, minHeight: 700)
        }
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 1320, height: 860)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Nuova spesa") { AppCommands.post(.newExpense) }
                    .keyboardShortcut("n", modifiers: [.command])
                Button("Nuova entrata") { AppCommands.post(.newIncome) }
                    .keyboardShortcut("n", modifiers: [.command, .shift])
                Button("Nuova voce di risparmio") { AppCommands.post(.newAsset) }
                    .keyboardShortcut("n", modifiers: [.command, .option])
            }
            CommandGroup(after: .saveItem) {
                Button("Backup ora") { store.backupNow() }
                    .keyboardShortcut("b", modifiers: [.command, .shift])
            }
        }

        // Finestra standard delle impostazioni (⌘,)
        Settings {
            SettingsView()
                .environment(store)
                .environment(\.locale, Fmt.locale)
                .frame(width: 560, height: 580)
                .background(Theme.canvas)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Necessario quando l'eseguibile viene lanciato fuori da un bundle .app (es. `swift run`).
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated {
            DataStore.shared.saveNow()
        }
    }
}

/// Scorciatoie da tastiera inoltrate alle viste.
enum AppCommand: String {
    case newExpense, newIncome, newAsset
}

enum AppCommands {
    static let notification = Notification.Name("GestionaleSpese.command")

    static func post(_ command: AppCommand) {
        NotificationCenter.default.post(name: notification, object: command.rawValue)
    }
}
