import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct DataBackupView: View {
    @Environment(DataStore.self) private var store
    @State private var restoreCandidate: URL?
    @State private var confirmReset = false
    @State private var backupTick = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageHeader(title: "Dati e backup", subtitle: "I tuoi dati restano solo su questo Mac") {
                    PrimaryButton(title: "Backup ora", icon: "externaldrive.fill.badge.plus", tint: Theme.income) {
                        store.backupNow()
                    }
                }

                HStack(alignment: .top, spacing: 20) {
                    statusCard
                    settingsCard
                }

                backupsList

                HStack(alignment: .top, spacing: 20) {
                    exportCard
                    dangerCard
                }
            }
            .padding(28)
        }
        .onAppear { store.backups.refresh(settings: store.data.settings) }
        .confirmationDialog(
            "Ripristinare questo backup?",
            isPresented: Binding(get: { restoreCandidate != nil }, set: { if !$0 { restoreCandidate = nil } }),
            titleVisibility: .visible
        ) {
            Button("Ripristina", role: .destructive) {
                if let url = restoreCandidate { store.restore(from: url) }
                restoreCandidate = nil
            }
            Button("Annulla", role: .cancel) { restoreCandidate = nil }
        } message: {
            Text("I dati attuali verranno sostituiti. Prima del ripristino viene comunque salvata una copia di sicurezza.")
        }
        .confirmationDialog("Azzerare tutti i dati?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Azzera tutto", role: .destructive) { store.resetAll() }
        } message: {
            Text("Entrate, spese, budget e risparmi verranno cancellati. Una copia verrà salvata nei backup.")
        }
    }

    // MARK: Stato

    private var statusCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                CardHeader(title: "Archivio", icon: "internaldrive.fill")
                HStack(spacing: 12) {
                    stat("\(store.data.incomes.count)", "Entrate", Theme.income)
                    stat("\(store.data.expenses.count)", "Spese", Theme.expense)
                    stat("\(store.data.assets.count)", "Risparmi", Theme.savings)
                }
                VStack(alignment: .leading, spacing: 6) {
                    labeled("Ultimo salvataggio", store.lastSaved.map(Fmt.timestamp) ?? "—")
                    labeled("Ultimo backup", store.backups.lastBackupDate.map(Fmt.timestamp) ?? "Nessuno")
                    labeled("File dati", Paths.dataFile.path)
                }
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([Paths.dataFile])
                } label: {
                    Label("Mostra nel Finder", systemImage: "folder")
                }
            }
        }
    }

    private func stat(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(color)
                .contentTransition(.numericText())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12).fill(color.opacity(0.08)))
    }

    private func labeled(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(.secondary).frame(width: 130, alignment: .leading)
            Text(value).textSelection(.enabled).lineLimit(2).truncationMode(.middle)
        }
        .font(.callout)
    }

    // MARK: Impostazioni backup

    private var settingsCard: some View {
        let settings = store.data.settings
        let folder = store.backups.folder(for: settings)
        return Card {
            VStack(alignment: .leading, spacing: 14) {
                CardHeader(title: "Backup automatici", subtitle: "Una copia completa al giorno, all'apertura o al salvataggio", icon: "clock.arrow.circlepath")
                Toggle("Attiva backup automatici", isOn: Binding(
                    get: { settings.autoBackup },
                    set: { v in store.updateSettings { $0.autoBackup = v } }
                ))
                .toggleStyle(.switch)
                Stepper(value: Binding(
                    get: { settings.backupRetention },
                    set: { v in store.updateSettings { $0.backupRetention = v } }
                ), in: 3...365, step: 1) {
                    Text("Conserva gli ultimi **\(settings.backupRetention)** backup automatici")
                }
                Text("I backup manuali non vengono mai cancellati automaticamente.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text("Cartella dei backup").font(.callout.weight(.medium))
                    Text(folder.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    HStack {
                        Button("Cambia cartella…") { chooseFolder() }
                        if settings.backupFolderPath != nil {
                            Button("Usa predefinita") { store.updateSettings { $0.backupFolderPath = nil } }
                        }
                        Button {
                            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                            NSWorkspace.shared.open(folder)
                        } label: {
                            Image(systemName: "arrow.up.forward.app")
                        }
                        .help("Apri nel Finder")
                    }
                    Text("Suggerimento: scegli una cartella su un disco esterno o su iCloud Drive per avere una copia anche fuori dal Mac.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Usa questa cartella"
        panel.message = "Scegli dove salvare i backup"
        if panel.runModal() == .OK, let url = panel.url {
            store.updateSettings { $0.backupFolderPath = url.path }
            store.backupNow()
        }
    }

    // MARK: Elenco backup

    private var backupsList: some View {
        Card(padding: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Backup disponibili").font(.headline)
                    Spacer()
                    Text("\(store.backups.files.count) file · \(Fmt.bytes(store.backups.files.reduce(0) { $0 + $1.size }))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(8)

                if store.backups.files.isEmpty {
                    Text("Ancora nessun backup. Ne verrà creato uno automaticamente appena inserisci dei dati, oppure premi “Backup ora”.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(8)
                } else {
                    ForEach(store.backups.files.prefix(40)) { file in
                        BackupRow(file: file) {
                            restoreCandidate = file.url
                        } onDelete: {
                            withAnimation(Theme.snappy) { store.backups.delete(file, settings: store.data.settings) }
                        }
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
            }
            .animation(Theme.snappy, value: store.backups.files.map(\.id))
        }
    }

    // MARK: Esporta / importa

    private var exportCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Esporta e importa", icon: "arrow.up.arrow.down.circle")
                Button { exportJSON() } label: {
                    Label("Esporta tutto (JSON)…", systemImage: "square.and.arrow.up")
                }
                Button { exportCSV() } label: {
                    Label("Esporta movimenti per Excel/Numbers (CSV)…", systemImage: "tablecells")
                }
                Button { importJSON() } label: {
                    Label("Importa / ripristina da file…", systemImage: "square.and.arrow.down")
                }
                Text("Il file JSON contiene tutto ed è lo stesso formato dei backup: puoi usarlo per spostare i dati su un altro Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var dangerCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "Altre azioni", icon: "exclamationmark.shield")
                if store.data.isEmpty {
                    Button { store.loadSampleData() } label: {
                        Label("Carica dati di esempio", systemImage: "sparkles")
                    }
                }
                Button(role: .destructive) { confirmReset = true } label: {
                    Label("Azzera tutti i dati…", systemImage: "trash")
                }
                Text("Utile per ripartire da zero dopo aver provato i dati di esempio.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private static let exportDate: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private func exportJSON() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "gestionale-spese-\(Self.exportDate.string(from: Date())).json"
        if panel.runModal() == .OK, let url = panel.url {
            store.exportJSON(to: url)
        }
    }

    private func exportCSV() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "movimenti-\(Self.exportDate.string(from: Date())).csv"
        if panel.runModal() == .OK, let url = panel.url {
            store.exportCSV(to: url)
        }
    }

    private func importJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.message = "Scegli un backup o un file esportato da Gestionale Spese"
        if panel.runModal() == .OK, let url = panel.url {
            restoreCandidate = url
        }
    }
}

private struct BackupRow: View {
    let file: BackupFile
    let onRestore: () -> Void
    let onDelete: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(
                icon: file.isManual ? "hand.tap.fill" : "clock.fill",
                color: file.isManual ? Theme.net : Theme.savings,
                size: 28
            )
            VStack(alignment: .leading, spacing: 1) {
                Text(Fmt.timestamp(file.date)).font(.callout.weight(.medium))
                Text(kindLabel + " · " + Fmt.bytes(file.size))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if hovering {
                HStack(spacing: 6) {
                    Button("Ripristina", action: onRestore)
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([file.url])
                    } label: {
                        Image(systemName: "folder")
                    }
                    .help("Mostra nel Finder")
                    Button(action: onDelete) {
                        Image(systemName: "trash").foregroundStyle(Theme.expense)
                    }
                    .help("Elimina backup")
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(hovering ? Theme.subtleFill : Color.clear))
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hovering = h } }
    }

    private var kindLabel: String {
        if file.name.hasPrefix(BackupManager.autoPrefix) { return "Automatico" }
        if file.name.hasPrefix(BackupManager.safetyPrefix) { return "Copia di sicurezza" }
        return "Manuale"
    }
}
