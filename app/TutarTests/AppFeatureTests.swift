// Copyright © 2026 Furkan Çakır. Licensed under GPLv3.

import AppIntents
import CoreData
import XCTest
@testable import Tutar

final class MoneyEntryTests: XCTestCase {
    func testDefaultEntryStartsWithWholeCurrencyUnits() {
        var entry = MoneyEntry()
        [4, 2, 5].forEach { entry.append($0) }
        XCTAssertEqual(entry.minorUnits, 42_500)
    }

    func testAutomaticCentsEntryAndDeletion() {
        var entry = MoneyEntry(mode: .automaticCents)
        [3, 0, 0, 0, 0, 0].forEach { entry.append($0) }
        XCTAssertEqual(entry.minorUnits, 300_000)
        entry.deleteLast()
        XCTAssertEqual(entry.minorUnits, 30_000)
    }

    func testDecimalEntryStopsAfterTwoFractionDigits() {
        var entry = MoneyEntry(mode: .decimal)
        [3, 0, 0, 0].forEach { entry.append($0) }
        entry.insertDecimalSeparator()
        [2, 5, 9].forEach { entry.append($0) }
        XCTAssertEqual(entry.minorUnits, 300_025)
        entry.deleteLast()
        XCTAssertEqual(entry.minorUnits, 300_020)
    }

    func testAutomaticEntryCanSwitchToLocalizedDecimalInput() {
        var entry = MoneyEntry(mode: .automaticCents)
        [3, 0, 0].forEach { entry.append($0) }
        entry.insertDecimalSeparator()
        [2, 5].forEach { entry.append($0) }
        XCTAssertEqual(entry.minorUnits, 30_025)
    }

    func testSavingsEntryKeepsSixDecimalPlaces() {
        var entry = MoneyEntry(decimal: 0, maximumFractionDigits: 6)
        [1, 2].forEach { entry.append($0) }
        entry.insertDecimalSeparator()
        [3, 4, 5, 6, 7, 8, 9].forEach { entry.append($0) }
        XCTAssertEqual(entry.decimalValue, Decimal(string: "12.345678"))
    }
}

final class AppFormatTests: XCTestCase {
    func testCurrencySelectionOverridesLanguageDefault() {
        XCTAssertEqual(AppFormat.currencyCode(language: .turkish, preferred: "USD"), "USD")
        XCTAssertEqual(AppFormat.currencyCode(language: .turkish, preferred: ""), "TRY")
    }

    func testAllISOCurrenciesAreAvailable() {
        XCTAssertGreaterThan(AppFormat.currencyCodes.count, 100)
        XCTAssertTrue(["TRY", "USD", "EUR", "JPY"].allSatisfy(AppFormat.currencyCodes.contains))
    }

    func testNetTotalLabelIsLocalized() {
        XCTAssertEqual(AppFormat.localized("summary.netTotal", language: .turkish), "Net toplam")
        XCTAssertEqual(AppFormat.localized("summary.netTotal", language: .english), "Net total")
    }

    func testTransactionDateUsesDayAndAbbreviatedMonthWithoutYear() throws {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.timeZone = TimeZone(secondsFromGMT: 0)
        components.year = 2026
        components.month = 8
        components.day = 6
        let date = try XCTUnwrap(components.date)

        let turkish = AppFormat.date(date, language: .turkish)
        let english = AppFormat.date(date, language: .english)
        XCTAssertTrue(turkish.contains("6"))
        XCTAssertTrue(turkish.localizedCaseInsensitiveContains("Ağu"))
        XCTAssertFalse(turkish.contains("2026"))
        XCTAssertTrue(english.contains("6"))
        XCTAssertFalse(english.contains("2026"))
    }
}

final class AnalysisPeriodTests: XCTestCase {
    func testLocalizedCalendarUsesTheSelectedLanguageWeekBoundary() throws {
        let timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let turkish = AnalysisPeriod.localizedCalendar(
            locale: Locale(identifier: "tr_TR"),
            timeZone: timeZone
        )
        let americanEnglish = AnalysisPeriod.localizedCalendar(
            locale: Locale(identifier: "en_US"),
            timeZone: timeZone
        )
        let date = try self.date(year: 2026, month: 9, day: 2, calendar: turkish)

        let turkishWeek = AnalysisPeriod.week.interval(containing: date, in: MonthPeriods(calendar: turkish))
        let americanWeek = AnalysisPeriod.week.interval(containing: date, in: MonthPeriods(calendar: americanEnglish))

        XCTAssertEqual(turkish.component(.weekday, from: turkishWeek.start), 2)
        XCTAssertEqual(americanEnglish.component(.weekday, from: americanWeek.start), 1)
        XCTAssertNotEqual(turkishWeek.start, americanWeek.start)
    }

    func testCalendarPeriodNavigationHandlesBoundariesLeapYearWeeksAndDST() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_GB")
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Istanbul"))
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4

        let december = try date(year: 2026, month: 12, day: 15, calendar: calendar)
        let january = AnalysisPeriod.month.date(byMoving: 1, from: december, in: MonthPeriods(calendar: calendar))
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: january), DateComponents(year: 2027, month: 1, day: 1))
        XCTAssertEqual(
            calendar.dateComponents(
                [.year, .month, .day],
                from: AnalysisPeriod.month.date(byMoving: -1, from: january, in: MonthPeriods(calendar: calendar))
            ),
            DateComponents(year: 2026, month: 12, day: 1)
        )

        let leapDay = try date(year: 2028, month: 2, day: 29, calendar: calendar)
        XCTAssertTrue(AnalysisPeriod.month.interval(containing: leapDay, in: MonthPeriods(calendar: calendar)).contains(leapDay))
        let nextYear = AnalysisPeriod.year.date(byMoving: 1, from: december, in: MonthPeriods(calendar: calendar))
        XCTAssertEqual(calendar.component(.year, from: nextYear), 2027)

        let yearEnd = try date(year: 2026, month: 12, day: 31, calendar: calendar)
        let week = AnalysisPeriod.week.interval(containing: yearEnd, in: MonthPeriods(calendar: calendar))
        XCTAssertTrue(week.contains(try date(year: 2027, month: 1, day: 1, calendar: calendar)))

        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let dstDate = try date(year: 2026, month: 3, day: 8, calendar: calendar)
        let dstWeek = AnalysisPeriod.week.interval(containing: dstDate, in: MonthPeriods(calendar: calendar))
        let followingWeek = AnalysisPeriod.week.date(byMoving: 1, from: dstDate, in: MonthPeriods(calendar: calendar))
        XCTAssertEqual(followingWeek, dstWeek.end)
    }

    private func date(year: Int, month: Int, day: Int, calendar: Calendar) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }
}

final class SavingsQuoteTests: XCTestCase {
    func testGoldOunceConvertsToPureAnd995GramTRY() {
        let pure = SavingsQuoteMath.metalPriceTRY(
            ounceUSD: Decimal(string: "4000")!,
            usdTRY: Decimal(string: "48")!
        )
        let gold995 = SavingsQuoteMath.metalPriceTRY(
            ounceUSD: Decimal(string: "4000")!,
            usdTRY: Decimal(string: "48")!,
            purity: Decimal(string: "0.995")!
        )
        XCTAssertEqual(NSDecimalNumber(decimal: pure).doubleValue, 6_172.94334, accuracy: 0.00001)
        XCTAssertEqual(NSDecimalNumber(decimal: gold995).doubleValue, NSDecimalNumber(decimal: pure * Decimal(string: "0.995")!).doubleValue, accuracy: 0.0001)
    }

    func testCrossRateUsesTheCurrencySelectedInSettings() {
        XCTAssertEqual(
            SavingsQuoteMath.crossRate(priceInTRY: 48, targetPriceInTRY: 60),
            Decimal(string: "0.8")
        )
        XCTAssertNil(SavingsQuoteMath.crossRate(priceInTRY: 48, targetPriceInTRY: 0))
    }

    func testTCMBParserRespectsCurrencyUnitAndHourlyGoldCodes() throws {
        let xml = """
        <Tarih_Date Tarih="05.08.2026">
          <Currency CurrencyCode="JPY"><Unit>100</Unit><ForexBuying>32.5000</ForexBuying></Currency>
          <doviz_kur_liste gecerlilik_tarihi="2026-8-5">
            <kur><doviz_cinsi>XAU</doviz_cinsi><birim>1</birim><alis>6367,96</alis></kur>
            <kur><doviz_cinsi>XAS</doviz_cinsi><birim>1</birim><alis>6399,96</alis></kur>
          </doviz_kur_liste>
        </Tarih_Date>
        """
        let quotes = try TCMBQuoteParser.parse(Data(xml.utf8))
        XCTAssertEqual(quotes["JPY"]?.priceTRY, Decimal(string: "0.325"))
        XCTAssertEqual(quotes["XAU995"]?.priceTRY, Decimal(string: "6367.96"))
        XCTAssertEqual(quotes["XAU1000"]?.priceTRY, Decimal(string: "6399.96"))
    }
}

@MainActor
final class SavingsDataTests: XCTestCase {
    func testHoldingRoundTripsThroughVersionThreeBackupWithoutLocation() throws {
        let source = DataController(inMemory: true, cloudEnabled: false)
        let holding = try source.saveHolding(
            asset: .XAU995,
            quantity: Decimal(string: "12.5")!,
            quoteMode: 1,
            manualPrice: Decimal(string: "6400")!,
            manualPriceCurrencyCode: "USD"
        )
        XCTAssertEqual(holding.wrappedQuantity, Decimal(string: "12.5"))

        let destination = DataController(inMemory: true, cloudEnabled: false)
        let result = try destination.importData(source.exportBackup(), fileExtension: "json", language: .turkish)
        let restored = try XCTUnwrap(destination.context.fetch(SavingsHolding.fetchRequest()).first)
        XCTAssertGreaterThan(result.imported, 0)
        XCTAssertNil(restored.institution)
        XCTAssertEqual(restored.wrappedAsset, .XAU995)
        XCTAssertEqual(restored.wrappedQuantity, Decimal(string: "12.5"))
        XCTAssertEqual(restored.wrappedManualPrice, Decimal(string: "6400"))
        XCTAssertEqual(restored.wrappedManualPriceCurrencyCode, "USD")
    }

    func testLegacyManualPriceDefaultsToTRY() throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        let holding = NSEntityDescription.insertNewObject(
            forEntityName: "SavingsHolding",
            into: controller.context
        ) as! SavingsHolding
        holding.manualPriceCurrencyCode = nil
        XCTAssertEqual(holding.wrappedManualPriceCurrencyCode, "TRY")
    }

    func testVersionTwoBackupWithoutManualCurrencyStillImportsAsTRY() throws {
        let source = DataController(inMemory: true, cloudEnabled: false)
        try source.saveHolding(
            asset: .USD,
            quantity: 100,
            quoteMode: 1,
            manualPrice: 48,
            manualPriceCurrencyCode: "TRY"
        )
        var backup = try XCTUnwrap(JSONSerialization.jsonObject(with: source.exportBackup()) as? [String: Any])
        backup["version"] = 2
        var holdings = try XCTUnwrap(backup["holdings"] as? [[String: Any]])
        holdings[0].removeValue(forKey: "manualPriceCurrencyCode")
        backup["holdings"] = holdings

        let destination = DataController(inMemory: true, cloudEnabled: false)
        _ = try destination.importData(
            JSONSerialization.data(withJSONObject: backup),
            fileExtension: "json",
            language: .turkish
        )
        let restored = try XCTUnwrap(destination.context.fetch(SavingsHolding.fetchRequest()).first)
        XCTAssertEqual(restored.wrappedManualPriceCurrencyCode, "TRY")
    }

    func testHoldingDoesNotCreateTransactionsOrBudgets() throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try controller.saveHolding(
            asset: .USD,
            quantity: 100,
            quoteMode: 0,
            manualPrice: 0,
            manualPriceCurrencyCode: "TRY"
        )
        XCTAssertEqual(try controller.context.count(for: Transaction.fetchRequest()), 0)
        XCTAssertEqual(try controller.context.count(for: Budget.fetchRequest()), 0)
        XCTAssertEqual(try controller.context.count(for: MainBudget.fetchRequest()), 0)
    }

    func testHoldingRoundTripsThroughCSVWithoutBecomingATransaction() throws {
        let source = DataController(inMemory: true, cloudEnabled: false)
        try source.saveHolding(
            asset: .XAG,
            quantity: Decimal(string: "125.75")!,
            quoteMode: 0,
            manualPrice: 0,
            manualPriceCurrencyCode: "TRY"
        )
        let destination = DataController(inMemory: true, cloudEnabled: false)
        let csv = try source.exportCSV(language: .english)
        XCTAssertFalse(String(decoding: csv, as: UTF8.self).contains("Institution"))
        _ = try destination.importData(csv, fileExtension: "csv", language: .english)
        let restored = try XCTUnwrap(destination.context.fetch(SavingsHolding.fetchRequest()).first)
        XCTAssertEqual(restored.wrappedAsset, .XAG)
        XCTAssertEqual(restored.wrappedQuantity, Decimal(string: "125.75"))
        XCTAssertNil(restored.institution)
        XCTAssertEqual(try destination.context.count(for: Transaction.fetchRequest()), 0)
    }
}

@MainActor
private final class AuthenticationProbe {
    private(set) var callCount = 0
    private var continuations: [CheckedContinuation<Bool, Never>] = []

    func authenticate(_: String) async -> Bool {
        callCount += 1
        return await withCheckedContinuation { continuations.append($0) }
    }

    func complete(_ result: Bool, at index: Int = 0) {
        continuations.remove(at: index).resume(returning: result)
    }
}

@MainActor
final class AppLockControllerTests: XCTestCase {
    func testStartupAndButtonRequestsUseOneAuthentication() async {
        let probe = AuthenticationProbe()
        let controller = makeController(probe)

        controller.requestAuthentication(reason: "Test")
        controller.start(enabled: true, reason: "Test", scenePhase: .active)

        await waitUntil { probe.callCount == 1 }
        probe.complete(true)
        await waitUntil { controller.state == .unlocked }
    }

    func testSuccessWhileInactiveUnlocksBeforeActive() async {
        let probe = AuthenticationProbe()
        let controller = makeController(probe)
        controller.start(enabled: true, reason: "Test", scenePhase: .active)
        await waitUntil { probe.callCount == 1 }

        controller.scenePhaseChanged(to: .inactive, lockEnabled: true, reason: "Test")
        probe.complete(true)
        await waitUntil { controller.state == .unlocked }

        controller.scenePhaseChanged(to: .active, lockEnabled: true, reason: "Test")
        XCTAssertEqual(controller.state, .unlocked)
        XCTAssertEqual(probe.callCount, 1)
    }

    func testSuccessWhileBackgroundWaitsUntilActive() async {
        let probe = AuthenticationProbe()
        let controller = makeController(probe)
        controller.start(enabled: true, reason: "Test", scenePhase: .active)
        await waitUntil { probe.callCount == 1 }

        controller.scenePhaseChanged(to: .background, lockEnabled: true, reason: "Test")
        probe.complete(true)
        await Task.yield()
        XCTAssertEqual(controller.state, .authenticating)

        controller.scenePhaseChanged(to: .active, lockEnabled: true, reason: "Test")
        XCTAssertEqual(controller.state, .unlocked)
        XCTAssertEqual(probe.callCount, 1)
    }

    func testActiveBeforeResultAlsoUnlocks() async {
        let probe = AuthenticationProbe()
        let controller = makeController(probe)
        controller.start(enabled: true, reason: "Test", scenePhase: .active)
        await waitUntil { probe.callCount == 1 }

        controller.scenePhaseChanged(to: .inactive, lockEnabled: true, reason: "Test")
        controller.scenePhaseChanged(to: .active, lockEnabled: true, reason: "Test")
        probe.complete(true)

        await waitUntil { controller.state == .unlocked }
        XCTAssertEqual(probe.callCount, 1)
    }

    func testFailureStaysLockedWithoutAutomaticRetry() async {
        let probe = AuthenticationProbe()
        let controller = makeController(probe)
        XCTAssertFalse(controller.canRetryAuthentication)
        controller.start(enabled: true, reason: "Test", scenePhase: .active)
        await waitUntil { probe.callCount == 1 }
        XCTAssertFalse(controller.canRetryAuthentication)

        probe.complete(false)
        await waitUntil { controller.state == .locked }
        XCTAssertTrue(controller.canRetryAuthentication)
        controller.scenePhaseChanged(to: .active, lockEnabled: true, reason: "Test")
        controller.scenePhaseChanged(to: .active, lockEnabled: true, reason: "Test")
        await Task.yield()

        XCTAssertEqual(probe.callCount, 1)
    }

    func testRealBackgroundStartsOneNewAuthentication() async {
        let probe = AuthenticationProbe()
        let controller = makeController(probe)
        controller.start(enabled: true, reason: "Test", scenePhase: .active)
        await waitUntil { probe.callCount == 1 }
        probe.complete(true)
        await waitUntil { controller.state == .unlocked }

        controller.scenePhaseChanged(to: .background, lockEnabled: true, reason: "Test")
        XCTAssertEqual(controller.state, .locked)
        XCTAssertFalse(controller.canRetryAuthentication)
        controller.scenePhaseChanged(to: .active, lockEnabled: true, reason: "Test")
        controller.scenePhaseChanged(to: .active, lockEnabled: true, reason: "Test")

        await waitUntil { probe.callCount == 2 }
        XCTAssertEqual(controller.state, .authenticating)
    }

    func testStaleResultCannotChangeReenabledLock() async {
        let probe = AuthenticationProbe()
        let controller = makeController(probe)
        controller.start(enabled: true, reason: "Test", scenePhase: .active)
        await waitUntil { probe.callCount == 1 }

        controller.setEnabled(false, reason: "Test", scenePhase: .active)
        controller.setEnabled(true, reason: "Test", scenePhase: .active)
        await waitUntil { probe.callCount == 2 }

        probe.complete(true)
        await Task.yield()
        XCTAssertEqual(controller.state, .authenticating)
        probe.complete(false)
        await waitUntil { controller.state == .locked }
    }

    private func makeController(_ probe: AuthenticationProbe) -> AppLockController {
        AppLockController(authenticate: probe.authenticate)
    }

    private func waitUntil(
        _ condition: @escaping @MainActor () -> Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        for _ in 0 ..< 100 {
            if condition() { return }
            await Task.yield()
        }
        XCTFail("Condition was not met", file: file, line: line)
    }
}

final class CSVCodecTests: XCTestCase {
    func testQuotedCSVValuesRoundTrip() throws {
        let rows = [
            ["Date", "Note", "Amount"],
            ["2026-08-04", "Coffee, beans\nand milk", "42.50"],
            ["2026-08-05", "He said \"hello\"", "10.00"]
        ]
        XCTAssertEqual(try CSVCodec.decode(CSVCodec.encode(rows)), rows)
    }

    func testUnclosedQuoteIsRejected() {
        XCTAssertThrowsError(try CSVCodec.decode("Date,Note\n2026-08-04,\"broken"))
    }
}

@MainActor
final class DataFeatureTests: XCTestCase {
    func testDimeCSVImportsAndDuplicateImportIsSkipped() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)
        let csv = """
        Date,Note,Amount,Category,Type
        2026-08-18,"Laptop, work",3000.00,Shopping,Expense
        """
        let data = try XCTUnwrap(csv.data(using: .utf8))

        let first = try controller.importData(data, fileExtension: "csv", language: .english)
        let second = try controller.importData(data, fileExtension: "csv", language: .english)
        XCTAssertEqual(first, DataTransferResult(imported: 1, skipped: 0))
        XCTAssertEqual(second, DataTransferResult(imported: 0, skipped: 1))

        let item = try XCTUnwrap(try controller.context.fetch(Transaction.fetchRequest()).first)
        XCTAssertEqual(item.note, "Laptop, work")
        XCTAssertEqual(item.amountMinorUnits, 300_000)
        XCTAssertEqual(item.category?.systemKey, "category.shopping")
    }

    func testCSVRejectsAmountOutsideSupportedRange() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)
        let csv = "Date,Note,Amount,Category,Type\n2026-08-18,Invalid,999999999999999999999,Shopping,Expense\n"
        let data = try XCTUnwrap(csv.data(using: .utf8))

        XCTAssertThrowsError(try controller.importData(data, fileExtension: "csv", language: .english))
        XCTAssertEqual(try controller.context.count(for: Transaction.fetchRequest()), 0)
    }

    func testCSVRestoresCategoryEmoji() async throws {
        let source = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(source)
        let category = try source.saveCategory(
            name: "Bookshelf",
            emoji: "📚",
            colour: "#232326",
            income: false
        )
        _ = try source.createTransaction(
            note: "Novel",
            category: category,
            income: false,
            amountMinorUnits: 2_500,
            date: .now
        )

        let destination = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(destination)
        _ = try destination.importData(
            source.exportCSV(language: .english),
            fileExtension: "csv",
            language: .english
        )

        let transaction = try XCTUnwrap(
            try destination.context.fetch(Transaction.fetchRequest()).first { $0.note == "Novel" }
        )
        XCTAssertEqual(transaction.category?.emoji, "📚")
    }

    func testCompleteBackupRestoresInstallmentsAndBudget() async throws {
        let source = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(source)
        let category = try XCTUnwrap(
            try source.context.fetch(Category.fetchRequest()).first { $0.systemKey == "category.market" }
        )
        _ = try source.saveCategory(
            category,
            name: category.displayName(language: .english),
            emoji: "🧺",
            colour: category.colour ?? "#232326",
            income: false
        )
        try source.createInstallments(
            note: "Computer",
            category: category,
            income: false,
            totalMinorUnits: 300_001,
            count: 3,
            firstDate: .now,
            intervalMonths: 1
        )
        try source.saveCategoryBudget(
            category: category,
            amountMinorUnits: 500_000,
            type: 3,
            startDate: .now
        )
        let backup = try source.exportBackup()

        let destination = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(destination)
        _ = try destination.importData(backup, fileExtension: "json", language: .english)
        _ = try destination.importData(backup, fileExtension: "json", language: .english)

        let transactions = try destination.context.fetch(Transaction.fetchRequest())
            .filter { $0.note == "Computer" }
            .sorted { $0.installmentIndex < $1.installmentIndex }
        XCTAssertEqual(transactions.map(\.amountMinorUnits), [100_000, 100_000, 100_001])
        XCTAssertEqual(transactions.map(\.installmentIndex), [1, 2, 3])
        XCTAssertEqual(try destination.context.count(for: Budget.fetchRequest()), 1)
        XCTAssertEqual(
            try destination.context.fetch(Category.fetchRequest()).filter { $0.systemKey == "category.market" }.count,
            1
        )
        XCTAssertEqual(
            try destination.context.fetch(Category.fetchRequest()).first { $0.systemKey == "category.market" }?.emoji,
            "🧺"
        )
    }

    func testMonthlyRecurringEntriesKeepExactlyOneUpcomingOccurrence() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)
        let category = try XCTUnwrap(try controller.context.fetch(Category.fetchRequest()).first { !$0.income })
        let calendar = Calendar.current
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 8, day: 31)))
        let reference = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 2, hour: 12)))
        let expected = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 30)))

        insertRecurring(in: controller, category: category, note: "Rent", date: start, type: 3)
        insertRecurring(in: controller, category: category, note: "Insurance", date: start, type: 3)
        try controller.save()
        try controller.materializeRecurringTransactions(through: reference)
        try controller.materializeRecurringTransactions(through: reference)

        let items = try controller.context.fetch(Transaction.fetchRequest())
            .filter { $0.note == "Rent" || $0.note == "Insurance" }
        XCTAssertEqual(items.count, 4)
        XCTAssertEqual(items.filter { $0.wrappedDate > reference }.count, 2)
        XCTAssertEqual(items.filter { $0.recurringType > 0 }.count, 2)
        XCTAssertTrue(items.filter { $0.wrappedDate > reference }.allSatisfy { $0.wrappedDate == expected })
        XCTAssertEqual(items.filter { $0.note == "Rent" }.count, 2)
        XCTAssertEqual(items.filter { $0.note == "Insurance" }.count, 2)
    }

    func testDailyRecurringEntryCatchesUpAndKeepsTomorrowUpcoming() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)
        let category = try XCTUnwrap(try controller.context.fetch(Category.fetchRequest()).first { !$0.income })
        let calendar = Calendar.current
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 8, day: 31)))
        let reference = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 2, hour: 12)))

        insertRecurring(in: controller, category: category, note: "Coffee", date: start, type: 1)
        try controller.save()
        try controller.materializeRecurringTransactions(through: reference)
        try controller.materializeRecurringTransactions(through: reference)

        let items = try controller.context.fetch(Transaction.fetchRequest())
            .filter { $0.note == "Coffee" }
            .sorted { $0.wrappedDate < $1.wrappedDate }
        XCTAssertEqual(items.count, 4)
        XCTAssertEqual(
            items.map { calendar.dateComponents([.month, .day], from: $0.wrappedDate) },
            [
                DateComponents(month: 8, day: 31),
                DateComponents(month: 9, day: 1),
                DateComponents(month: 9, day: 2),
                DateComponents(month: 9, day: 3)
            ]
        )
        XCTAssertEqual(items.filter { $0.wrappedDate > reference }.count, 1)
        XCTAssertEqual(items.filter { $0.recurringType > 0 }.count, 1)
    }

    func testFutureRecurringEntryDoesNotMaterializeAnotherOccurrence() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)
        let category = try XCTUnwrap(try controller.context.fetch(Category.fetchRequest()).first { !$0.income })
        let calendar = Calendar.current
        let reference = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 2, hour: 12)))
        let future = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 30)))

        insertRecurring(in: controller, category: category, note: "Future", date: future, type: 3)
        try controller.save()
        try controller.materializeRecurringTransactions(through: reference)

        let items = try controller.context.fetch(Transaction.fetchRequest()).filter { $0.note == "Future" }
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.recurringType, 3)
    }

    func testSyncedDuplicateRecurringMarkerCollapsesToOneOccurrence() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)
        let category = try XCTUnwrap(try controller.context.fetch(Category.fetchRequest()).first { !$0.income })
        let calendar = Calendar.current
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 8, day: 31)))
        let reference = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 2, hour: 12)))

        // Two devices each materialized the same series; iCloud merged both copies.
        insertRecurring(in: controller, category: category, note: "Salary", date: start, type: 3)
        insertRecurring(in: controller, category: category, note: "Salary", date: start, type: 3)
        insertRecurring(in: controller, category: category, note: "Bonus", date: start, type: 3)
        try controller.save()
        try controller.materializeRecurringTransactions(through: reference)

        let salaries = try controller.context.fetch(Transaction.fetchRequest()).filter { $0.note == "Salary" }
        XCTAssertEqual(salaries.count, 2)
        XCTAssertEqual(salaries.filter { $0.recurringType > 0 }.count, 1)
        XCTAssertEqual(try controller.context.fetch(Transaction.fetchRequest()).filter { $0.note == "Bonus" }.count, 2)
    }

    private func insertRecurring(
        in controller: DataController,
        category: Tutar.Category,
        note: String,
        date: Date,
        type: Int
    ) {
        let transaction = NSEntityDescription.insertNewObject(
            forEntityName: "Transaction",
            into: controller.context
        ) as! Transaction
        controller.configure(
            transaction,
            note: note,
            category: category,
            income: false,
            amountMinorUnits: 1_000,
            date: date
        )
        transaction.onceRecurring = true
        transaction.recurringType = Int16(type)
        transaction.recurringCoefficient = 1
    }

    func testDeletingUsedCategoryIsRejectedWithoutChangingTransactions() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)
        let category = try controller.saveCategory(
            name: "Books",
            emoji: "📚",
            colour: "#007AFF",
            income: false
        )
        let transaction = try controller.createTransaction(
            note: "Novel",
            category: category,
            income: false,
            amountMinorUnits: 2_500,
            date: .now
        )

        XCTAssertThrowsError(try controller.deleteCategory(category)) { error in
            XCTAssertEqual(error as? CategoryError, .inUse)
        }
        XCTAssertFalse(transaction.isDeleted)
        XCTAssertEqual(transaction.category, category)
        XCTAssertEqual(try controller.context.count(for: Transaction.fetchRequest()), 1)
    }

    func testCategoryRequiresOneRealEmoji() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)

        for valid in ["🛒", "👨‍👩‍👧‍👦", "👩🏽‍💻", "🇹🇷", "1️⃣"] {
            XCTAssertTrue(CategoryEmoji.isValid(valid), valid)
        }
        for invalid in ["", "A", "1", "TL", "+", "circle.fill", "🛒📚"] {
            XCTAssertFalse(CategoryEmoji.isValid(invalid), invalid)
        }
        XCTAssertThrowsError(try controller.saveCategory(
            name: "Text symbol",
            emoji: "+",
            colour: "#232326",
            income: false
        )) { error in
            XCTAssertEqual(error as? CategoryError, .invalidEmoji)
        }
    }

    func testCSVWithoutCategoriesUsesTypeSpecificOtherCategories() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)
        let csv = "Date,Note,Amount,Category,Type\n2026-08-18,Coffee,10.00,,Expense\n2026-08-18,Gift,20.00,,Income\n"
        let data = try XCTUnwrap(csv.data(using: .utf8))

        XCTAssertEqual(
            try controller.importData(data, fileExtension: "csv", language: .english),
            DataTransferResult(imported: 2, skipped: 0)
        )
        let imported = try controller.context.fetch(Transaction.fetchRequest())
            .filter { ["Coffee", "Gift"].contains($0.note ?? "") }
        XCTAssertEqual(imported.first { !$0.income }?.category?.systemKey, "category.other")
        XCTAssertEqual(imported.first { $0.income }?.category?.systemKey, "category.otherIncome")
    }

    func testSuggestedCategoryKeepsLocalizationAndCannotBeAddedTwice() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)

        let category = try controller.saveCategory(
            name: "category.housing",
            emoji: "🏠",
            colour: "#6B6258",
            income: false,
            systemKey: "category.housing"
        )

        XCTAssertEqual(category.displayName(language: .turkish), "Konut")
        XCTAssertEqual(category.displayName(language: .english), "Housing")
        XCTAssertThrowsError(try controller.saveCategory(
            name: "category.housing",
            emoji: "🏠",
            colour: "#6B6258",
            income: false,
            systemKey: "category.housing"
        )) { error in
            XCTAssertEqual(error as? CategoryError, .duplicate)
        }
    }

    func testCategoryEmojiMustBeUnique() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)
        let category = try controller.saveCategory(
            name: "Books",
            emoji: "📚",
            colour: "#232326",
            income: false
        )

        _ = try controller.saveCategory(
            category,
            name: "Reading",
            emoji: "📚",
            colour: "#232326",
            income: false
        )
        XCTAssertThrowsError(try controller.saveCategory(
            name: "Library",
            emoji: "📚",
            colour: "#232326",
            income: true
        )) { error in
            XCTAssertEqual(error as? CategoryError, .duplicateEmoji)
        }
    }

    func testDuplicateCloudCategoriesMergeWithoutLosingRelatedData() async throws {
        let controller = DataController(inMemory: true, cloudEnabled: false)
        try await waitUntilLoaded(controller)
        let original = try XCTUnwrap(
            try controller.context.fetch(Category.fetchRequest()).first { $0.systemKey == "category.market" }
        )
        let initialCategoryCount = try controller.context.count(for: Category.fetchRequest())
        original.id = UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF")
        original.emoji = "🧺"
        original.dateCreated = Date(timeIntervalSince1970: 1)

        let duplicate = NSEntityDescription.insertNewObject(
            forEntityName: "Category",
            into: controller.context
        ) as! Tutar.Category
        let survivorID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        duplicate.id = survivorID
        duplicate.systemKey = original.systemKey
        duplicate.name = original.name
        duplicate.emoji = "🛒"
        duplicate.colour = original.colour
        duplicate.income = original.income
        duplicate.order = original.order
        duplicate.dateCreated = Date(timeIntervalSince1970: 2)

        for (category, note) in [(original, "Local"), (duplicate, "Cloud")] {
            let transaction = NSEntityDescription.insertNewObject(
                forEntityName: "Transaction",
                into: controller.context
            ) as! Transaction
            controller.configure(
                transaction,
                note: note,
                category: category,
                income: false,
                amountMinorUnits: 1_000,
                date: .now
            )
        }
        let template = NSEntityDescription.insertNewObject(
            forEntityName: "TemplateTransaction",
            into: controller.context
        ) as! TemplateTransaction
        template.id = UUID()
        template.note = "Recurring"
        template.amount = 10
        template.category = original

        for (category, date, amount) in [
            (original, Date(timeIntervalSince1970: 1), 100.0),
            (duplicate, Date(timeIntervalSince1970: 2), 200.0)
        ] {
            let budget = NSEntityDescription.insertNewObject(forEntityName: "Budget", into: controller.context) as! Budget
            budget.id = UUID()
            budget.dateCreated = date
            budget.amount = amount
            budget.category = category
        }

        XCTAssertEqual(try controller.deduplicateCategories(), 1)
        try controller.save()

        let categories = try controller.context.fetch(Category.fetchRequest())
        let survivor = try XCTUnwrap(categories.first { $0.systemKey == "category.market" })
        let transactions = try controller.context.fetch(Transaction.fetchRequest())
        XCTAssertEqual(categories.count, initialCategoryCount)
        XCTAssertEqual(survivor.id, survivorID)
        XCTAssertEqual(survivor.emoji, "🧺")
        XCTAssertEqual(transactions.count, 2)
        XCTAssertTrue(transactions.allSatisfy { $0.category == survivor })
        XCTAssertEqual(try controller.context.fetch(TemplateTransaction.fetchRequest()).first?.category, survivor)
        XCTAssertEqual(try controller.context.fetch(Budget.fetchRequest()).filter { $0.category == survivor }.map(\.amount), [200])
        XCTAssertEqual(try controller.deduplicateCategories(), 0)
    }

    private func waitUntilLoaded(_ controller: DataController) async throws {
        for _ in 0 ..< 100 where !controller.isStoreLoaded && controller.loadError == nil {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        if let error = controller.loadError { throw error }
        XCTAssertTrue(controller.isStoreLoaded)
    }
}

final class ExportIntentTests: XCTestCase {
    @MainActor
    func testShortcutFilesMatchSettingsFormats() async throws {
        let backup = try await ExportBackupIntent().perform()
        let json = try XCTUnwrap(backup.value)
        XCTAssertEqual(json.filename, "Tutar.json")
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: json.data) as? [String: Any])
        XCTAssertEqual(object["format"] as? String, "com.furkancakir.tutar.backup")
        XCTAssertEqual(object["version"] as? Int, 3)
        for key in ["categories", "transactions", "budgets", "overallBudgets", "templates", "holdings"] {
            XCTAssertNotNil(object[key] as? [Any], key)
        }

        let transactions = try await ExportCSVIntent().perform()
        let csv = try XCTUnwrap(transactions.value)
        XCTAssertEqual(csv.filename, "Tutar.csv")
        XCTAssertEqual(csv.data, try DataController.shared.exportCSV(language: .system))
    }
}

extension ExportIntentTests {
    @MainActor
    func testLatestTransactionUsesCreationTimeAndExclusiveCutoff() async throws {
        let intent = LatestTransactionsIntent()
        let empty = try await intent.perform()
        XCTAssertEqual(empty.value, "[]")
        let controller = DataController.shared
        let category = try XCTUnwrap(controller.context.fetch(Category.fetchRequest()).first { !$0.income })
        let first = try controller.createTransaction(note: "first", category: category, income: false,
                                                     amountMinorUnits: 100, date: .now)
        let note = "a, \"b\"\nc"
        let last = try controller.createTransaction(note: note, category: category, income: false,
                                                    amountMinorUnits: 1234, date: Date(timeIntervalSince1970: 0))
        defer {
            controller.context.delete(last)
            controller.context.delete(first)
            try? controller.context.save()
        }
        let cutoff = Date(timeIntervalSince1970: 100)
        first.createdAt = cutoff
        last.createdAt = cutoff.addingTimeInterval(1)
        try controller.context.save()

        func rows(_ json: String?) throws -> [[String: Any]] {
            try XCTUnwrap(JSONSerialization.jsonObject(with: Data(XCTUnwrap(json).utf8)) as? [[String: Any]])
        }
        let latest = try await intent.perform()
        let result = try rows(latest.value)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?["id"] as? String, last.id?.uuidString)
        XCTAssertEqual(result.first?["note"] as? String, note)
        XCTAssertEqual(result.first?["amount"] as? Double, 12.34)
        intent.since = cutoff
        let filtered = try await intent.perform()
        XCTAssertEqual(try rows(filtered.value).count, 1)
        intent.since = cutoff.addingTimeInterval(-1)
        let both = try await intent.perform()
        XCTAssertEqual(try rows(both.value).count, 2)
    }
}
