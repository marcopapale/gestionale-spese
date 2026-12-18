import Foundation
import Observation
import SwiftUI

enum Paths {
    static var appSupport: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("GestionaleSpese", isDirectory: true)
    }

    static var dataFile: URL { appSupport.appendingPathComponent("dati.json") }

    static var defaultBackupFolder: URL { appSupport.appendingPathComponent("Backup", isDirectory: true) }
}

struct Toast: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let icon: String
    var isError: Bool = false
}

@MainActor
@Observable
final class DataStore {
    static let shared = DataStore()

    var data: AppData = AppData() {
        didSet { if !isLoading { scheduleSave() } }
    }

    private(set) var lastSaved: Date?
    var toast: Toast?

    let backups = BackupManager()

    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var toastTask: Task<Void, Never>?

    private init() {
        load()
    }

    // MARK: - Persistenza

    static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }

    static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    func encodedData() throws -> Data {
        try Self.encoder().encode(data)
    }

    private func load() {
        isLoading = true
        defer { isLoading = false }
        let fm = FileManager.default
        try? fm.createDirectory(at: Paths.appSupport, withIntermediateDirectories: true)

        if fm.fileExists(atPath: Paths.dataFile.path) {
            do {
                let raw = try Data(contentsOf: Paths.dataFile)
                data = try Self.decoder().decode(AppData.self, from: raw)
                lastSaved = (try? Paths.dataFile.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            } catch {
                // File danneggiato: lo mettiamo da parte e proviamo l'ultimo backup.
                let stamp = Int(Date().timeIntervalSince1970)
                let aside = Paths.appSupport.appendingPathComponent("dati-danneggiato-\(stamp).json")
                try? fm.moveItem(at: Paths.dataFile, to: aside)
                backups.refresh(settings: AppSettings())
                if let latest = backups.files.first,
                   let raw = try? Data(contentsOf: latest.url),
                   let restored = try? Self.decoder().decode(AppData.self, from: raw) {
                    data = restored
                    showToast("Dati recuperati dall'ultimo backup", icon: "lifepreserver.fill")
                } else {
                    showToast("Impossibile leggere i dati", icon: "exclamationmark.triangle.fill", isError: true)
                }
            }
        }
        backups.refresh(settings: data.settings)
        if !data.hasNoRecords, let encoded = try? encodedData() {
            backups.autoBackupIfNeeded(data: encoded, isEmpty: false, settings: data.settings)
        }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        do {
            try FileManager.default.createDirectory(at: Paths.appSupport, withIntermediateDirectories: true)
            let encoded = try encodedData()
            try encoded.write(to: Paths.dataFile, options: .atomic)
            lastSaved = Date()
            backups.autoBackupIfNeeded(data: encoded, isEmpty: data.hasNoRecords, settings: data.settings)
        } catch {
            showToast("Errore di salvataggio: \(error.localizedDescription)", icon: "exclamationmark.triangle.fill", isError: true)
        }
    }

    // MARK: - Toast

    func showToast(_ text: String, icon: String = "checkmark.circle.fill", isError: Bool = false) {
        toastTask?.cancel()
        withAnimation(Theme.bouncy) {
            toast = Toast(text: text, icon: icon, isError: isError)
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { self?.toast = nil }
        }
    }

    // MARK: - Movimenti

    func transactions(_ kind: TransactionKind) -> [Transaction] { data[kind] }

    func upsert(_ transaction: Transaction, kind: TransactionKind) {
        var list = data[kind]
        if let index = list.firstIndex(where: { $0.id == transaction.id }) {
            list[index] = transaction
            data[kind] = list
            showToast("Modifiche salvate")
        } else {
            list.append(transaction)
            data[kind] = list
            showToast(kind == .income ? "Entrata aggiunta" : "Spesa aggiunta",
                      icon: kind == .income ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill")
        }
    }

    func duplicate(_ transaction: Transaction, kind: TransactionKind) {
        var copy = transaction
        copy.id = UUID()
        copy.title += " (copia)"
        data[kind].append(copy)
        showToast("Duplicato", icon: "plus.square.on.square")
    }

    func delete(_ transaction: Transaction, kind: TransactionKind) {
        data[kind].removeAll { $0.id == transaction.id }
        showToast("Eliminato", icon: "trash.fill")
    }

    // MARK: - Patrimonio

    func upsert(_ asset: Asset) {
        if let index = data.assets.firstIndex(where: { $0.id == asset.id }) {
            data.assets[index] = asset
            showToast("Modifiche salvate")
        } else {
            data.assets.append(asset)
            showToast("Voce di risparmio aggiunta", icon: "banknote.fill")
        }
    }

    func delete(_ asset: Asset) {
        data.assets.removeAll { $0.id == asset.id }
        showToast("Eliminato", icon: "trash.fill")
    }

    func addValuation(to assetID: UUID, value: Double, date: Date) {
        guard let index = data.assets.firstIndex(where: { $0.id == assetID }) else { return }
        data.assets[index].valuations.append(Valuation(date: date, value: value))
        showToast("Valore aggiornato", icon: "chart.line.uptrend.xyaxis")
    }

    func deleteValuation(_ valuationID: UUID, from assetID: UUID) {
        guard let index = data.assets.firstIndex(where: { $0.id == assetID }) else { return }
        data.assets[index].valuations.removeAll { $0.id == valuationID }
    }

    func asset(_ id: UUID) -> Asset? { data.assets.first { $0.id == id } }

    // MARK: - Budget

    func setBudget(_ value: Double?, for category: String) {
        if let value, value > 0 {
            data.budgets[category] = value
        } else {
            data.budgets.removeValue(forKey: category)
        }
    }

    // MARK: - Backup, esportazione, ripristino

    @discardableResult
    func backupNow() -> Bool {
        do {
            saveNow()
            try backups.createBackup(data: encodedData(), settings: data.settings, prefix: BackupManager.manualPrefix)
            showToast("Backup creato", icon: "externaldrive.fill.badge.checkmark")
            return true
        } catch {
            showToast("Backup non riuscito: \(error.localizedDescription)", icon: "exclamationmark.triangle.fill", isError: true)
            return false
        }
    }

    /// Sostituisce i dati con quelli del file indicato, dopo aver salvato una copia di sicurezza.
    func restore(from url: URL) {
        do {
            let raw = try Data(contentsOf: url)
            var restored = try Self.decoder().decode(AppData.self, from: raw)
            // Le impostazioni dei backup restano quelle di questo Mac.
            restored.settings = data.settings
            try backups.createBackup(data: encodedData(), settings: data.settings, prefix: BackupManager.safetyPrefix)
            withAnimation(Theme.snappy) { data = restored }
            saveNow()
            showToast("Dati ripristinati", icon: "arrow.counterclockwise.circle.fill")
        } catch {
            showToast("File non valido: \(error.localizedDescription)", icon: "exclamationmark.triangle.fill", isError: true)
        }
    }

    func exportJSON(to url: URL) {
        do {
            try encodedData().write(to: url, options: .atomic)
            showToast("Esportazione completata", icon: "square.and.arrow.up.fill")
        } catch {
            showToast("Esportazione non riuscita", icon: "exclamationmark.triangle.fill", isError: true)
        }
    }

    func exportCSV(to url: URL) {
        func esc(_ s: String) -> String {
            let needsQuotes = s.contains(";") || s.contains("\"") || s.contains("\n")
            let escaped = s.replacingOccurrences(of: "\"", with: "\"\"")
            return needsQuotes ? "\"\(escaped)\"" : escaped
        }
        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "it_IT")
        dayFormatter.dateFormat = "dd/MM/yyyy"
        var lines = ["Tipo;Data;Descrizione;Categoria;Importo;Ricorrenza;Fine;Metodo di pagamento;Note"]
        for kind in TransactionKind.allCases {
            for t in data[kind].sorted(by: { $0.date < $1.date }) {
                let amount = t.amount.formatted(.number.locale(Fmt.locale).grouping(.never).precision(.fractionLength(2)))
                lines.append([
                    kind == .income ? "Entrata" : "Spesa",
                    dayFormatter.string(from: t.date),
                    esc(t.title),
                    esc(Categories.info(t.category, kind: kind).name),
                    amount,
                    t.recurrence.label,
                    t.endDate.map { dayFormatter.string(from: $0) } ?? "",
                    esc(t.paymentMethod),
                    esc(t.note),
                ].joined(separator: ";"))
            }
        }
        do {
            // BOM per far riconoscere UTF-8 a Excel/Numbers
            let content = "\u{FEFF}" + lines.joined(separator: "\n")
            try content.write(to: url, atomically: true, encoding: .utf8)
            showToast("CSV esportato", icon: "tablecells.fill")
        } catch {
            showToast("Esportazione non riuscita", icon: "exclamationmark.triangle.fill", isError: true)
        }
    }

    func updateSettings(_ change: (inout AppSettings) -> Void) {
        change(&data.settings)
        backups.refresh(settings: data.settings)
    }

    func resetAll() {
        _ = try? backups.createBackup(data: encodedData(), settings: data.settings, prefix: BackupManager.safetyPrefix)
        let settings = data.settings
        withAnimation(Theme.snappy) {
            data = AppData()
            data.settings = settings
        }
        showToast("Tutti i dati sono stati azzerati (copia salvata nei backup)", icon: "trash.fill")
    }

    func loadSampleData() {
        let settings = data.settings
        var sample = SampleData.make()
        sample.settings = settings
        withAnimation(Theme.snappy) { data = sample }
        showToast("Dati di esempio caricati", icon: "sparkles")
    }
}
