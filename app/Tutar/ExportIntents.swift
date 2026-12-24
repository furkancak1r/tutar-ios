// Copyright © 2026 Furkan Çakır. Licensed under GPLv3.

import AppIntents
import Combine
import UniformTypeIdentifiers

@MainActor
private func exportFile(backup: Bool) async throws -> IntentFile {
    let defaults = UserDefaults.tutar
    let language = AppLanguage(rawValue: defaults.string(forKey: "appLanguage") ?? "") ?? .system
    if defaults.bool(forKey: "biometricLock") {
        let reason = AppFormat.localized("settings.lock.reason", language: language)
        guard await DeviceAuthentication.authenticate(reason: reason) else { throw CancellationError() }
    }

    let controller = DataController.shared
    for await (loaded, error) in controller.$isStoreLoaded.combineLatest(controller.$loadError).values {
        if let error { throw error }
        if loaded { break }
    }
    try Task.checkCancellation()
    if backup {
        return IntentFile(data: try controller.exportBackup(), filename: "Tutar.json", type: .json)
    }
    return IntentFile(data: try controller.exportCSV(language: language), filename: "Tutar.csv", type: .commaSeparatedText)
}

struct ExportBackupIntent: AppIntent {
    static var title: LocalizedStringResource = "Export Tutar full backup"
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }

    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        .result(value: try await exportFile(backup: true))
    }
}

struct ExportCSVIntent: AppIntent {
    static var title: LocalizedStringResource = "Export Tutar transactions as CSV"
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }

    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        .result(value: try await exportFile(backup: false))
    }
}

struct TutarShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ExportBackupIntent(), phrases: ["Back up \(.applicationName)"],
                    shortTitle: "settings.export.backup", systemImageName: "externaldrive")
        AppShortcut(intent: ExportCSVIntent(), phrases: ["Export transactions from \(.applicationName)"],
                    shortTitle: "settings.export.csv", systemImageName: "tablecells")
    }
}
