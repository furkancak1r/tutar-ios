// Copyright © 2026 Furkan Çakır. Licensed under GPLv3.

import AppIntents
import Combine
import CoreData
import UniformTypeIdentifiers

@MainActor
private func shortcutData() async throws -> (DataController, AppLanguage) {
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
    return (controller, language)
}

@MainActor
private func exportFile(backup: Bool) async throws -> IntentFile {
    let (controller, language) = try await shortcutData()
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

struct LatestTransactionsIntent: AppIntent {
    static var title: LocalizedStringResource = "Get latest Tutar transaction"
    static var description = IntentDescription("Returns the latest entry as a JSON array. Set a date to get all entries added after it.")
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }

    @Parameter(title: "Added after", kind: .dateTime)
    var since: Date?

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let (controller, language) = try await shortcutData()
        let request = Transaction.fetchRequest()
        request.sortDescriptors = [
            NSSortDescriptor(key: "createdAt", ascending: false),
            NSSortDescriptor(key: "id", ascending: false)
        ]
        if let since {
            request.predicate = NSPredicate(format: "createdAt > %@", since as NSDate)
        } else {
            request.fetchLimit = 1
        }

        let format = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        let rows = try controller.context.fetch(request).map { transaction -> [String: Any] in
            [
                "id": transaction.id?.uuidString as Any,
                "date": transaction.date?.formatted(format) as Any,
                "createdAt": transaction.createdAt?.formatted(format) as Any,
                "note": transaction.note ?? "",
                "amount": transaction.amount,
                "income": transaction.income,
                "categoryName": transaction.category?.displayName(language: language) ?? "",
                "categoryEmoji": transaction.category?.emoji ?? ""
            ]
        }
        let json = try JSONSerialization.data(withJSONObject: rows)
        return .result(value: String(decoding: json, as: UTF8.self))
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
