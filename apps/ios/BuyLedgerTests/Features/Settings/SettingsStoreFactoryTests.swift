//
//  SettingsStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Foundation
import Observation
import Testing

@testable import BuyLedger

/// `SettingsStoreFactory` 的單元測試，涵蓋偏好的讀寫、App 鎖定的驗證結果與 Preview 的固定內容
///
/// - Note: 畫面的值沒有到達預期時不會停止等待，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct SettingsStoreFactoryTests {

    /// 驗證還沒有保存過設定時，建立的 handle 顯示預設偏好、裝置的辨識類型與傳入的版本，模型選單還在取得
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("沒有保存過設定時顯示預設偏好")
    func make_沒有保存過設定_顯示預設偏好() async throws {
        try await withSettings { environment in
            // Given
            let factory = makeFactory(environment)
            var expected = SettingsViewState.sample
            expected.aiModel = SettingsViewState.AIModel(
                id: "claude-sonnet-5-6",
                name: "claude-sonnet-5-6"
            )
            expected.aiModelOptions = .loading
            expected.biometryType = .faceID
            expected.appVersion = "1.7.0 (312)"
            // 畫面出現時才讀取金鑰的來源
            expected.aiKeySource = nil

            // When
            let handle = factory.make(makeRequest(appVersion: "1.7.0 (312)"))

            // Then
            #expect(handle.host.viewState == expected)
            #expect(handle.close() == [])
        }
    }

    /// 驗證設定服務保存過的內容，由共用 Store 讀出來和設定服務讀出來相同
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("已保存的設定讀出來和設定服務相同")
    func make_設定服務保存過的設定_讀出相同內容() async throws {
        // Given
        let defaultsStore = MockUserDefaultsStore()
        let service = makeService(defaultsStore)
        service.save(
            SettingsSnapshot(
                language: .english,
                defaultCurrency: .jpy,
                monthlyProfitGoalTWD: .literal("12345.67"),
                isAISummaryEnabled: true,
                aiSummaryProvider: .anthropic,
                aiSummaryModel: "claude-haiku-5-5",
                isBiometricUnlockEnabled: true,
                telemetryConsent: .granted
            )
        )
        let expected = service.load()
        try await withSettings(defaultsStore: defaultsStore) { environment in
            // When
            let handle = makeFactory(environment).make(makeRequest())
            let viewState = handle.host.viewState

            // Then
            #expect(viewState.language == expected.language)
            #expect(viewState.defaultCurrency == expected.defaultCurrency)
            #expect(viewState.monthlyProfitGoalTWD == expected.monthlyProfitGoalTWD)
            #expect(viewState.isAISummaryEnabled == expected.isAISummaryEnabled)
            #expect(viewState.aiModel.id == expected.aiSummaryModel)
            #expect(viewState.isBiometricUnlockEnabled == expected.isBiometricUnlockEnabled)
            #expect(viewState.isTelemetryAllowed == expected.telemetryConsent.isAllowed)
            #expect(handle.close() == [])
        }
    }

    // spectra-scenario: migration-diagnostics / A new installation
    // spectra-scenario: shared-presentation-store / A platform without legacy data
    /// 驗證只有回報沒有舊資料時，設定頁不提供資料遷移的入口
    ///
    /// - Parameter legacyData: 舊版資料的狀態
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test(
        "沒有舊資料時不提供資料遷移的入口",
        arguments: [.absent, .pendingImport, .imported] as [LegacyDataState]
    )
    func make_舊資料狀態_決定資料遷移的入口(legacyData: LegacyDataState) async throws {
        try await withSettings(defaultsStore: MockUserDefaultsStore()) { environment in
            // When
            let handle = makeFactory(environment).make(makeRequest(legacyData: legacyData))

            // Then
            #expect(handle.host.viewState.showsMigrationStatusEntry == (legacyData != .absent))
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: shared-presentation-store / Changing the default currency
    /// 驗證變更預設幣別後畫面立刻更新，寫進 `UserDefaults` 的鍵與值和設定服務寫入的相同
    ///
    /// - Throws: 建立或關閉共用物件、等待寫入失敗時丟出錯誤
    @Test("變更預設幣別後寫入的鍵與值和設定服務相同")
    func send_變更預設幣別_寫入內容和設定服務相同() async throws {
        // Given
        let defaultsStore = MockUserDefaultsStore()
        let serviceDefaultsStore = MockUserDefaultsStore()
        var expected = SettingsSnapshot.default
        expected.defaultCurrency = .jpy
        makeService(serviceDefaultsStore).save(expected)
        try await withSettings(defaultsStore: defaultsStore) { environment in
            let handle = makeFactory(environment).make(makeRequest())

            // When
            handle.host.send(SettingsIntent.DefaultCurrencySelected(code: "JPY"))
            let currency = handle.host.viewState.defaultCurrency
            try await environment.object.waitForCommits()

            // Then
            #expect(currency == .jpy)
            #expect(savedValues(in: defaultsStore) == savedValues(in: serviceDefaultsStore))
            #expect(makeService(defaultsStore).load() == expected)
            #expect(handle.close() == [])
        }
    }

    /// 驗證修改後立刻關閉時，寫入仍然完成
    ///
    /// - Throws: 建立或關閉共用物件、等待寫入失敗時丟出錯誤
    @Test("修改後立刻關閉時仍然寫入")
    func close_修改後立刻關閉_完成寫入() async throws {
        // Given
        let defaultsStore = MockUserDefaultsStore()
        var expected = SettingsSnapshot.default
        expected.monthlyProfitGoalTWD = 120_000
        try await withSettings(defaultsStore: defaultsStore) { environment in
            let handle = makeFactory(environment).make(makeRequest())
            handle.host.send(SettingsIntent.MonthlyGoalChanged(amountTwd: "120000"))

            // When
            handle.detach()
            let outputs = handle.close()
            try await environment.object.waitForCommits()

            // Then
            #expect(outputs == [])
            #expect(makeService(defaultsStore).load() == expected)
        }
    }

    // spectra-scenario: app-lock / Successful authentication enables protection
    /// 驗證驗證成功後開關才開啟，理由文字使用系統語言而不是 App 的語言偏好
    ///
    /// - Parameter scenario: 系統語言與預期的理由文字
    /// - Throws: 建立或關閉共用物件、等待畫面的值失敗時丟出錯誤
    @Test("驗證成功後開啟 App 鎖定，理由文字使用系統語言", arguments: ReasonScenario.allCases)
    func send_開啟App鎖定且驗證成功_依系統語言要求驗證並開啟(
        scenario: ReasonScenario
    ) async throws {
        // Given
        let reasons = LockedValue<[String]>([])
        let biometrics = BiometricAuthService(
            isAvailable: { true },
            authenticate: { reason in
                reasons.withValue { $0.append(reason) }
                return .success
            },
            biometryType: { .faceID }
        )
        try await withSettings(biometrics: biometrics, locale: scenario.locale) { environment in
            let handle = makeFactory(environment).make(makeRequest())

            // When
            handle.host.send(SettingsIntent.AppLockToggled(isEnabled: true))
            try await waitUntil(handle.host) { $0.isBiometricUnlockEnabled }

            // Then
            #expect(reasons.value == [scenario.expectedReason])
            #expect(handle.host.viewState.alert == nil)
            #expect(handle.close() == [])
        }
    }

    // spectra-scenario: app-lock / Failed authentication leaves protection off
    // spectra-scenario: app-lock / Unsupported device cannot enable protection
    /// 驗證驗證失敗、取消或裝置不支援時開關維持關閉並顯示說明，不通知父層也不寫入，關閉說明後可以再試
    ///
    /// - Parameter scenario: 無法啟用的原因與預期的說明
    /// - Throws: 建立或關閉共用物件、等待畫面的值失敗時丟出錯誤
    @Test("無法啟用 App 鎖定時開關維持關閉並顯示說明", arguments: RejectionScenario.allCases)
    func send_開啟App鎖定但無法啟用_維持關閉並顯示說明(
        scenario: RejectionScenario
    ) async throws {
        // Given
        let defaultsStore = MockUserDefaultsStore()
        try await withSettings(
            defaultsStore: defaultsStore,
            biometrics: scenario.biometrics
        ) { environment in
            let handle = makeFactory(environment).make(makeRequest())

            // When
            handle.host.send(SettingsIntent.AppLockToggled(isEnabled: true))
            let isEnabledAfterToggle = handle.host.viewState.isBiometricUnlockEnabled
            try await waitUntil(handle.host) { $0.alert != nil }
            let rejected = handle.host.viewState
            handle.host.send(SettingsIntent.AlertDismissed.shared)
            try await environment.object.waitForCommits()

            // Then
            #expect(!isEnabledAfterToggle)
            #expect(!rejected.isBiometricUnlockEnabled)
            #expect(rejected.alert == scenario.expectedAlert)
            #expect(handle.host.viewState.alert == nil)
            #expect(!handle.host.viewState.isBiometricUnlockEnabled)
            #expect(savedValues(in: defaultsStore).isEmpty)
            #expect(handle.close() == [])
        }
    }

    /// 驗證點資料遷移狀態頁的入口後交出一次前往該頁的輸出
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("點資料遷移狀態頁的入口後交出前往該頁的輸出")
    func send_點資料遷移狀態頁入口_交出前往該頁的輸出() async throws {
        try await withSettings { environment in
            // Given
            let handle = makeFactory(environment).make(makeRequest())

            // When
            handle.host.send(SettingsIntent.MigrationStatusTapped.shared)

            // Then
            #expect(handle.close() == [.navigate(.migrationStatus)])
        }
    }

    // spectra-scenario: api-key-handling / The saved value is never shown
    /// 驗證儲存自己的金鑰後關閉 sheet 並改用自己的，清除後改回由 BuyLedger 提供
    ///
    /// - Throws: 建立或關閉共用物件失敗，或等待期間測試被取消時丟出錯誤
    @Test("儲存與清除自己的金鑰後，來源跟著改變")
    func send_儲存後清除自己的金鑰_來源跟著改變() async throws {
        // Given
        let credentialStore = MockCredentialStore()
        try await withSettings(credentialStore: credentialStore) { environment in
            let handle = makeFactory(environment).make(makeRequest())
            let host = handle.host
            host.send(SettingsIntent.ScreenAppeared.shared)
            try await waitUntil(host) { $0.aiKeySource == .provided }

            // When
            host.send(SettingsIntent.AiKeyEditorOpened.shared)
            host.send(
                SettingsIntent.AiKeySaveTapped(
                    key: SharedCapabilities.SecretText(value: " test-own-key ")
                )
            )
            try await waitUntil(host) { $0.aiKeyEditor == nil }
            let sourceAfterSaving = host.viewState.aiKeySource
            let savedCredentials = await credentialStore.credentials
            host.send(SettingsIntent.AiKeyEditorOpened.shared)
            host.send(SettingsIntent.AiKeyClearConfirmed.shared)
            try await waitUntil(host) { $0.aiKeyEditor == nil }

            // Then
            #expect(sourceAfterSaving == .own)
            #expect(savedCredentials == ["anthropic": "test-own-key"])
            #expect(host.viewState.aiKeySource == .provided)
            #expect(await credentialStore.credentials == [:])
            #expect(handle.close() == [])
        }
    }

    /// 驗證 Preview 的 handle 顯示固定的偏好與傳入的版本，送出意圖不改變內容也不產生輸出
    @Test("Preview 的 handle 顯示固定偏好而且沒有輸出")
    func previewValue_固定偏好_送出意圖沒有輸出() {
        // Given
        let handle = SettingsStoreFactory.previewValue.make(
            SettingsStoreFactory.Request(appVersion: "1.7.0", legacyData: .imported)
        )
        var expected = SettingsViewState.sample
        expected.appVersion = "1.7.0"

        // When
        handle.host.send(SettingsIntent.AiSummaryToggled(isEnabled: true))

        // Then
        #expect(handle.host.viewState == expected)
        #expect(handle.close() == [])
    }
}

// MARK: - Nested Types

extension SettingsStoreFactoryTests {

    /// 系統語言與驗證理由文字的組合
    enum ReasonScenario: CaseIterable, Sendable {

        /// 系統使用正體中文
        case traditionalChinese

        /// 系統使用英文
        case english

        /// 這個情境的系統語言
        var locale: Locale {
            switch self {
            case .traditionalChinese:
                Locale(identifier: "zh-Hant")

            case .english:
                Locale(identifier: "en")
            }
        }

        /// 預期系統驗證對話框顯示的理由
        var expectedReason: String {
            switch self {
            case .traditionalChinese:
                "驗證身份以解鎖 App"

            case .english:
                "Authenticate to unlock the app"
            }
        }
    }

    /// 無法啟用 App 鎖定的原因
    enum RejectionScenario: CaseIterable, Sendable {

        /// 驗證失敗
        case failed

        /// 使用者取消驗證
        case cancelled

        /// 裝置目前不能進行本機驗證
        case unsupported

        /// 這個情境的本機驗證服務
        var biometrics: BiometricAuthService {
            switch self {
            case .failed:
                BiometricAuthService(
                    isAvailable: { true },
                    authenticate: { _ in .failure },
                    biometryType: { .faceID }
                )

            case .cancelled:
                BiometricAuthService(
                    isAvailable: { true },
                    authenticate: { _ in .cancelled },
                    biometryType: { .faceID }
                )

            case .unsupported:
                BiometricAuthService(
                    isAvailable: { false },
                    authenticate: { _ in .success },
                    biometryType: { .unavailable }
                )
            }
        }

        /// 預期顯示的說明
        var expectedAlert: SettingsViewState.Alert {
            switch self {
            case .failed, .cancelled:
                .authenticationFailed

            case .unsupported:
                .deviceUnsupported
            }
        }
    }
}

private extension SettingsStoreFactoryTests {

    /// 送給設定頁共用 Store 的意圖
    typealias SettingsIntent = SharedPresentation.settings.SettingsIntent
}

// MARK: - Private Method

private extension SettingsStoreFactoryTests {

    /// 以指定的偏好儲存與本機驗證建立共用物件後執行測試，結束時關閉並刪除暫存目錄
    ///
    /// - Parameters:
    ///   - defaultsStore: 共用物件讀寫的偏好儲存
    ///   - credentialStore: 共用物件讀寫的自填金鑰
    ///   - biometrics: 啟用 App 鎖定時的本機驗證，預設支援 Face ID 而且驗證成功
    ///   - locale: 系統語言
    ///   - body: 使用共用物件的測試
    /// - Throws: 建立暫存目錄、`body`、關閉共用物件或刪除目錄失敗時丟出錯誤
    func withSettings(
        defaultsStore: MockUserDefaultsStore = MockUserDefaultsStore(),
        credentialStore: MockCredentialStore = MockCredentialStore(),
        biometrics: BiometricAuthService = BiometricAuthService(
            isAvailable: { true },
            authenticate: { _ in .success },
            biometryType: { .faceID }
        ),
        locale: Locale = Locale(identifier: "zh-Hant"),
        _ body: (KotlinReference<SharedEnvironment>) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: directory.configuration(),
                bindings: makeBindings(
                    defaultsStore: defaultsStore,
                    credentialStore: credentialStore,
                    biometrics: biometrics,
                    locale: locale
                )
            )
        )
        try await body(environment)
        try await environment.object.close()
        try directory.remove()
    }

    /// 建立只有偏好儲存與本機驗證使用正式實作的平台功能，其餘是固定內容的替身
    ///
    /// - Parameters:
    ///   - defaultsStore: 讀寫的偏好儲存
    ///   - credentialStore: 讀寫的自填金鑰
    ///   - biometrics: 本機驗證服務
    ///   - locale: 系統語言
    /// - Returns: 不連網也不讀寫真正 `UserDefaults` 的平台功能
    func makeBindings(
        defaultsStore: MockUserDefaultsStore,
        credentialStore: MockCredentialStore,
        biometrics: BiometricAuthService,
        locale: Locale
    ) -> IosPlatformBindings {
        IosPlatformBindings(
            storeFaultReporter: RecordingStoreFaultReporter(),
            network: IosNetworkBindings(
                exchangeRates: StubExchangeRateProvider(),
                currencyCatalog: StubCurrencyCatalogProvider(),
                backendAi: StubBackendAiService()
            ),
            aiSummary: IosAiSummaryBindings(
                generator: StubAiSummaryGenerator(),
                userCredentials: SharedSecureCredentialStorage(makeStore: { credentialStore })
            ),
            device: IosDeviceBindings(
                preferences: SharedPreferenceStorage(
                    makeStore: { defaultsStore },
                    notificationCenter: NotificationCenter()
                ),
                biometrics: SharedBiometricAuthenticator(locale: locale) { biometrics },
                calendar: StubLedgerCalendarSource(),
                environmentEvents: StubAppEnvironmentEvents(),
                calendarReminders: StubCalendarReminderScheduler(),
                systemSettings: StubSystemSettingsOpener(),
                telemetry: StubTelemetryCollector()
            )
        )
    }

    /// 建立使用共用物件的工廠
    ///
    /// - Parameter environment: 測試的共用物件
    /// - Returns: 設定頁 Store 的工廠
    func makeFactory(
        _ environment: KotlinReference<SharedEnvironment>
    ) -> SettingsStoreFactory {
        SettingsStoreFactory.live(environment: environment)
    }

    /// 建立設定頁的要求
    ///
    /// - Parameters:
    ///   - appVersion: 設定頁要呈現的 App 版本
    ///   - legacyData: 舊版資料的狀態，預設為已經匯入
    /// - Returns: 設定頁的要求
    func makeRequest(
        appVersion: String = "1.0",
        legacyData: LegacyDataState = .imported
    ) -> SettingsStoreFactory.Request {
        SettingsStoreFactory.Request(appVersion: appVersion, legacyData: legacyData)
    }

    /// 建立讀寫指定偏好儲存的設定服務
    ///
    /// - Parameter defaultsStore: 讀寫的偏好儲存
    /// - Returns: 正式的設定服務
    func makeService(_ defaultsStore: MockUserDefaultsStore) -> SettingsService {
        SettingsService(userDefaultsStore: defaultsStore)
    }

    /// 偏好儲存收到的寫入，同一個鍵寫入多次時取最後一次
    ///
    /// - Parameter defaultsStore: 記錄寫入的偏好儲存
    /// - Returns: 各個鍵最後寫入的值，型別不同就不相等
    func savedValues(in defaultsStore: MockUserDefaultsStore) -> [String: AnyHashable] {
        var values: [String: AnyHashable] = [:]
        for argument in defaultsStore.stringSetReceivedArguments {
            values[argument.key] = argument.value
        }
        for argument in defaultsStore.doubleSetReceivedArguments {
            values[argument.key] = argument.value
        }
        for argument in defaultsStore.boolSetReceivedArguments {
            values[argument.key] = argument.value
        }
        return values
    }

    /// 訂閱宿主的狀態通知，等到畫面的值符合條件
    ///
    /// - Parameters:
    ///   - host: 設定頁的宿主
    ///   - isSatisfied: 畫面的值是否符合
    /// - Throws: 等待期間測試被取消時丟出 `CancellationError`
    func waitUntil(
        _ host: SettingsStoreFactory.Host,
        isSatisfied: (SettingsViewState) -> Bool
    ) async throws {
        let observation = Task { await host.observe {} }
        defer { observation.cancel() }
        while !isSatisfied(host.viewState) {
            try Task.checkCancellation()
            let changed = Signal()
            withObservationTracking {
                _ = host.viewState
            } onChange: {
                changed.send()
            }
            await changed.wait()
        }
    }
}
