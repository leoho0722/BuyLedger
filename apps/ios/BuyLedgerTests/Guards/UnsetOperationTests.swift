//
//  UnsetOperationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// 確認測試沒有指定的替身操作被呼叫時測試會失敗，問題說明也寫出操作的名稱
@Suite(.timeLimit(.hangLimit))
struct UnsetOperationTests {

    // spectra-scenario: app-layer-boundaries / An unset operation of a test double is called
    // spectra-scenario: test-guard-effectiveness / A missing override fails the test
    /// 驗證系統功能的替身沒有指定任何操作時，每個操作被呼叫都讓測試失敗並指名操作
    ///
    /// - Parameter call: 操作的名稱與呼叫方式
    /// - Throws: 操作在回報問題之外另外丟出錯誤時原樣丟出
    @Test("沒有指定的操作被呼叫時指名操作", arguments: UnsetOperationTests.platformCalls)
    func unset_呼叫沒有指定的操作_測試失敗並指名操作(call: UnsetCall<AppPlatform>) async throws {
        // Given
        let platform = AppPlatform.unset

        // When / Then
        try await withKnownIssue {
            try await call.run(platform)
        } matching: { issue in
            names(call.operation, in: issue)
        }
    }

    // spectra-scenario: app-layer-boundaries / An unset operation of a test double is called
    // spectra-scenario: test-guard-effectiveness / Setting one operation keeps the others strict
    /// 驗證替身只指定讀取時讀取照常回傳，受測程式改呼叫寫入就讓測試失敗並指名寫入的操作
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("只指定讀取的替身被呼叫寫入時指名寫入")
    func unset_只指定讀取而受測程式呼叫寫入_測試失敗並指名寫入() async throws {
        // Given
        var service = CurrencyMetadataService.unset
        service.fetchCodes = { () throws(CurrencyMetadataServiceError) in [.jpy] }
        let provider = SharedCurrencyCatalogProvider(
            makeService: { [service] in service },
            record: UnsetOperation(name: "SharedCurrencyCatalogProvider.record").returningNothing()
        )

        // When
        let codes = try await provider.cachedCodes()

        // Then
        #expect(codes == ["JPY"])
        try await withKnownIssue {
            _ = try await provider.refreshIfStale(maxAgeSeconds: 0)
        } matching: { issue in
            names("CurrencyMetadataService.refreshIfStale", in: issue)
        }
    }

    /// 驗證沒有指定的操作回報問題之後交出佔位的值，問題說明帶著呼叫端傳入的參數
    @Test("回報問題之後交出佔位的值並寫出參數")
    func returning_被呼叫_交出佔位的值並寫出參數() {
        // Given
        let operation: @Sendable (_ name: String, _ count: Int) -> Int = UnsetOperation(
            name: "Sample.save"
        ).returning(7)
        var output: Int?

        // When
        withKnownIssue {
            output = operation("現金", 3)
        } matching: { issue in
            names("Sample.save", in: issue)
                && issue.comments.contains { $0.rawValue.contains(#"("現金", 3)"#) }
        }

        // Then
        #expect(output == 7)
    }
}

// MARK: - Nested Types

extension UnsetOperationTests {

    /// 替身的一個操作；`Target` 是替身的型別
    struct UnsetCall<Target: Sendable>: CustomTestStringConvertible, Sendable {

        /// 問題說明要寫出的操作名稱
        let operation: String

        /// 呼叫替身的這個操作
        let run: @Sendable (_ target: Target) async throws -> Void

        /// 測試報告顯示的案例名稱
        var testDescription: String {
            operation
        }
    }
}

// MARK: - Private Method

private extension UnsetOperationTests {

    /// 系統功能替身的每一個操作
    static var platformCalls: [UnsetCall<AppPlatform>] {
        systemValueCalls + storeCalls + deviceServiceCalls + networkServiceCalls
    }

    /// 系統值、時間變更、設定、Firebase、遙測與診斷的操作
    static var systemValueCalls: [UnsetCall<AppPlatform>] {
        [
            UnsetCall(operation: "AppPlatform.now") { _ = $0.now() },
            UnsetCall(operation: "AppPlatform.makeUUID") { _ = $0.makeUUID() },
            UnsetCall(operation: "SignificantTimeChangeService.changes") {
                _ = $0.significantTimeChangeService.changes()
            },
            UnsetCall(operation: "SettingsService.load") { _ = $0.settingsService.load() },
            UnsetCall(operation: "SettingsService.save") {
                $0.settingsService.save(SettingsSnapshot())
            },
            UnsetCall(operation: "FirebaseSetupClient.installAppCheckProvider") {
                $0.firebaseSetupClient.installAppCheckProvider()
            },
            UnsetCall(operation: "FirebaseSetupClient.configureApp") {
                $0.firebaseSetupClient.configureApp()
            },
            UnsetCall(operation: "TelemetryService.discardStoredRecords") {
                $0.telemetryService.discardStoredRecords()
            },
            UnsetCall(operation: "TelemetryService.prepareCollection") {
                $0.telemetryService.prepareCollection(true)
            },
            UnsetCall(operation: "TelemetryService.setCollectionAllowed") {
                $0.telemetryService.setCollectionAllowed(true)
            },
            UnsetCall(operation: "TelemetryService.recordMigrationSummary") {
                $0.telemetryService.recordMigrationSummary(
                    .switched(MigrationSwitchSummary(failure: nil, recordCounts: [:], duration: 1))
                )
            },
            UnsetCall(operation: "CrashDiagnosticsClient.record") {
                $0.crashDiagnosticsClient.record("訊息")
            },
        ]
    }

    /// 偏好儲存、App 設定來源與安全儲存的操作
    static var storeCalls: [UnsetCall<AppPlatform>] {
        [
            UnsetCall(operation: "UserDefaultsStoreProtocol.string") {
                _ = $0.userDefaultsStore.string(forKey: "key")
            },
            UnsetCall(operation: "UserDefaultsStoreProtocol.double") {
                _ = $0.userDefaultsStore.double(forKey: "key")
            },
            UnsetCall(operation: "UserDefaultsStoreProtocol.bool") {
                _ = $0.userDefaultsStore.bool(forKey: "key")
            },
            UnsetCall(operation: "UserDefaultsStoreProtocol.hasValue") {
                _ = $0.userDefaultsStore.hasValue(forKey: "key")
            },
            UnsetCall(operation: "UserDefaultsStoreProtocol.set") {
                $0.userDefaultsStore.set("USD", forKey: "key")
            },
            UnsetCall(operation: "UserDefaultsStoreProtocol.set") {
                $0.userDefaultsStore.set(Double(5), forKey: "key")
            },
            UnsetCall(operation: "UserDefaultsStoreProtocol.set") {
                $0.userDefaultsStore.set(true, forKey: "key")
            },
            UnsetCall(operation: "CredentialStoreProtocol.credential") {
                _ = try await $0.credentialStore.credential(for: "anthropic")
            },
            UnsetCall(operation: "CredentialStoreProtocol.save") {
                try await $0.credentialStore.save("key", for: "anthropic")
            },
            UnsetCall(operation: "CredentialStoreProtocol.deleteCredential") {
                try await $0.credentialStore.deleteCredential(for: "anthropic")
            },
        ]
    }

    /// 本機驗證、行事曆提醒與系統設定頁的操作
    static var deviceServiceCalls: [UnsetCall<AppPlatform>] {
        [
            UnsetCall(operation: "BiometricAuthService.isAvailable") {
                _ = $0.biometricAuthService.isAvailable()
            },
            UnsetCall(operation: "BiometricAuthService.authenticate") {
                _ = await $0.biometricAuthService.authenticate("理由")
            },
            UnsetCall(operation: "BiometricAuthService.biometryType") {
                _ = $0.biometricAuthService.biometryType()
            },
            UnsetCall(operation: "CalendarReminderService.currentAccess") {
                _ = $0.calendarReminderService.currentAccess()
            },
            UnsetCall(operation: "CalendarReminderService.requestAccess") {
                _ = await $0.calendarReminderService.requestAccess()
            },
            UnsetCall(operation: "CalendarReminderService.addReminder") {
                _ = try await $0.calendarReminderService.addReminder(
                    "標題",
                    TestEnvironment.fixedNow,
                    0
                )
            },
            UnsetCall(operation: "CalendarReminderService.removeReminder") {
                try await $0.calendarReminderService.removeReminder("event")
            },
            UnsetCall(operation: "OpenSettingsService.open") {
                await $0.openSettingsService.open()
            },
        ]
    }

    /// 匯率、幣別主檔與 AI 摘要的操作
    static var networkServiceCalls: [UnsetCall<AppPlatform>] {
        [
            UnsetCall(operation: "BackendClient.fetchResponse") {
                _ = try await $0.backendClient.fetchResponse(.aiModels)
            },
            UnsetCall(operation: "ExchangeRateService.fetchLatest") {
                _ = try await $0.exchangeRateService.fetchLatest(.jpy)
            },
            UnsetCall(operation: "AISummaryService.streamSummary") {
                _ = $0.aiSummaryService.streamSummary("提示", .anthropic, "model", .apiKey("key"))
            },
            UnsetCall(operation: "AppPlatform.makeCurrencyMetadataService") {
                _ = $0.makeCurrencyMetadataService(RecordingCurrencyCache())
            },
            UnsetCall(operation: "CurrencyMetadataService.fetchCodes") { _ in
                _ = try await CurrencyMetadataService.unset.fetchCodes()
            },
            UnsetCall(operation: "CurrencyMetadataService.refreshIfStale") { _ in
                _ = try await CurrencyMetadataService.unset.refreshIfStale(0)
            },
        ]
    }

    /// 判斷問題說明是否指名這個操作，名稱只有開頭相同的操作不算
    ///
    /// - Parameters:
    ///   - operation: 操作的名稱
    ///   - issue: 測試記錄的問題
    /// - Returns: 有指名時為 `true`
    func names(_ operation: String, in issue: Issue) -> Bool {
        issue.comments.contains { $0.rawValue.contains("called \(operation) without setting it") }
    }
}
