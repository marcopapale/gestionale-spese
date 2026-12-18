import Foundation
import Observation

struct BackupFile: Identifiable, Hashable {
    let url: URL
    let date: Date
    let size: Int64
    let isManual: Bool

    var id: URL { url }
    var name: String { url.lastPathComponent }
}

/// Gestisce le copie di sicurezza dei dati in una cartella locale.
/// Ogni backup è un file JSON completo e autonomo, leggibile anche senza l'app.
@MainActor
@Observable
final class BackupManager {
    private(set) var files: [BackupFile] = []
    @ObservationIgnored private var verifiedBackup: BackupFile?

    static let autoPrefix = "backup-auto-"
    static let manualPrefix = "backup-manuale-"
    static let safetyPrefix = "backup-prima-del-ripristino-"

    private let fileNameFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return f
    }()

    var lastBackupDate: Date? { files.first?.date }

    func folder(for settings: AppSettings) -> URL {
        if let path = settings.backupFolderPath, !path.isEmpty {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        return Paths.defaultBackupFolder
    }

    func refresh(settings: AppSettings) {
        let dir = folder(for: settings)
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            files = []
            return
        }
        files = urls
            .filter { $0.pathExtension == "json" && $0.lastPathComponent.hasPrefix("backup-") }
            .compactMap { url in
                let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
                return BackupFile(
                    url: url,
                    date: values?.contentModificationDate ?? .distantPast,
                    size: Int64(values?.fileSize ?? 0),
                    isManual: !url.lastPathComponent.hasPrefix(Self.autoPrefix)
                )
            }
            .sorted { $0.date > $1.date }
    }

    @discardableResult
    func createBackup(data: Data, settings: AppSettings, prefix: String) throws -> URL {
        let dir = folder(for: settings)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(prefix + fileNameFormatter.string(from: Date()) + ".json")
        try data.write(to: url, options: .atomic)
        prune(settings: settings)
        refresh(settings: settings)
        return url
    }

    /// Crea un backup automatico se l'ultimo ha più di 24 ore, non esiste o non contiene dati.
    /// Un archivio vuoto non viene mai salvato: occuperebbe il posto del primo backup utile.
    func autoBackupIfNeeded(data: Data, isEmpty: Bool, settings: AppSettings) {
        guard settings.autoBackup, !isEmpty else { return }
        refresh(settings: settings)
        if let last = files.first(where: { !$0.isManual }),
           Date().timeIntervalSince(last.date) <= 60 * 60 * 24,
           hasRecords(last) { return }
        _ = try? createBackup(data: data, settings: settings, prefix: Self.autoPrefix)
    }

    /// `false` se il backup è vuoto o illeggibile. L'esito positivo viene ricordato per non rileggere il file a ogni salvataggio.
    private func hasRecords(_ file: BackupFile) -> Bool {
        if verifiedBackup == file { return true }
        guard let raw = try? Data(contentsOf: file.url),
              let content = try? DataStore.decoder().decode(AppData.self, from: raw),
              !content.hasNoRecords else { return false }
        verifiedBackup = file
        return true
    }

    /// Mantiene solo gli ultimi N backup automatici. Quelli manuali non vengono mai cancellati.
    func prune(settings: AppSettings) {
        refresh(settings: settings)
        let autos = files.filter { !$0.isManual }
        let keep = max(settings.backupRetention, 1)
        guard autos.count > keep else { return }
        for file in autos.dropFirst(keep) {
            try? FileManager.default.removeItem(at: file.url)
        }
    }

    func delete(_ file: BackupFile, settings: AppSettings) {
        try? FileManager.default.removeItem(at: file.url)
        refresh(settings: settings)
    }
}
