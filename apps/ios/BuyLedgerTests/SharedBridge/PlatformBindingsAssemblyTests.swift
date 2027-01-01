//
//  PlatformBindingsAssemblyTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import Foundation
import Testing

@testable import BuyLedger

/// `PlatformBindingsAssembly` 把各能力接到 `AppPlatform` 的系統功能
@Suite(.timeLimit(.hangLimit))
struct PlatformBindingsAssemblyTests {

    // MARK: - Properties

    /// 回到前景的訊號
    private let foregroundSignal = AppForegroundSignal()

    /// 驗證建立平台功能時不呼叫任何系統功能；沒有指定的系統功能一被呼叫就會讓測試失敗
    @Test("建立平台功能時不呼叫任何系統功能")
    func makeBindings_沒有指定系統功能_建立成功() {
        // Given
        let assembly = makeAssembly(platform: .unset)

        // When
        let bindings = assembly.makeBindings()

        // Then
        #expect(bindings.aiSummary.generator.isAvailable())
    }

    /// 驗證匯率與幣別清單的能力呼叫交給組裝的服務，幣別服務在平台功能建立之後才放進來
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("匯率與幣別清單呼叫交給組裝的服務")
    func makeNetworkCapabilities_指定服務_呼叫指定的服務() async throws {
        // Given
        let calls = EventLog()
        var platform = AppPlatform.unset
        platform.exchangeRateService = ExchangeRateService(
            fetchLatest: { base throws(APIError) in
                calls.append("fetchLatest:\(base.rawValue)")
                return FXRateSnapshot(
                    date: Date(timeIntervalSince1970: 0),
                    base: base,
                    rates: [:],
                    source: nil
                )
            }
        )
        let currencyMetadata = DeferredCurrencyMetadata()
        let assembly = makeAssembly(platform: platform, currencyMetadata: currencyMetadata)
        let rates = assembly.makeExchangeRateProvider()
        let catalog = assembly.makeCurrencyCatalogProvider()
        currencyMetadata.provide(
            CurrencyMetadataService(
                fetchCodes: { () throws(CurrencyMetadataServiceError) in [.jpy] },
                refreshIfStale: { _ throws(CurrencyMetadataServiceError) in
                    calls.append("refreshIfStale")
                    return true
                }
            )
        )

        // When
        _ = try await rates.fetchLatest(baseCurrencyCode: "JPY")
        _ = try await catalog.refreshIfStale(maxAgeSeconds: 0)
        let codes = try await catalog.cachedCodes()

        // Then
        #expect(codes == ["JPY"])
        #expect(calls.events == ["fetchLatest:JPY", "refreshIfStale"])
    }

    /// 驗證自填金鑰的能力呼叫交給組裝的安全儲存
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("自填金鑰呼叫交給組裝的安全儲存")
    func makeUserCredentialStorage_指定儲存_讀寫指定的儲存() async throws {
        // Given
        let credentialStore = MockCredentialStore()
        var platform = AppPlatform.unset
        platform.credentialStore = credentialStore
        let storage = makeAssembly(platform: platform).makeUserCredentialStorage()

        // When
        _ = try await storage.save(
            account: "anthropic",
            credential: SharedCapabilities.SecretText(value: "test-own-key")
        )
        let saved = await credentialStore.credentials
        let found = try await storage.read(account: "anthropic")
        _ = try await storage.delete(account: "anthropic")

        // Then
        #expect(saved == ["anthropic": "test-own-key"])
        let foundKey = (found as? SharedCapabilities.CredentialReadResult.Found)?.credential
        #expect(foundKey?.reveal() == "test-own-key")
        #expect(await credentialStore.credentials == [:])
    }

    /// 驗證 AI 憑證與模型選單的能力呼叫交給組裝的後端用戶端
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("AI 憑證與模型選單呼叫交給組裝的後端用戶端")
    func makeBackendAIProvider_指定用戶端_呼叫指定的用戶端() async throws {
        // Given
        let paths = EventLog()
        var platform = AppPlatform.unset
        platform.backendClient = BackendClient(
            fetchResponse: { route throws(APIError) in
                paths.append(route.path)
                throw .http(statusCode: 503)
            }
        )
        let provider = makeAssembly(platform: platform).makeBackendAIProvider()

        // When
        _ = try await provider.issueCredential(providerId: "anthropic")
        _ = try await provider.fetchModelMenu()

        // Then
        #expect(paths.events == ["/v1/ai-credentials", "/v1/ai-models"])
    }

    /// 驗證 AI 摘要的能力呼叫交給組裝的服務，並使用請求帶的憑證
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("AI 摘要呼叫交給組裝的服務")
    func makeAISummaryGenerator_指定服務_呼叫指定的服務() async throws {
        // Given
        let credentials = LockedValue<[AISummaryCredential]>([])
        var platform = AppPlatform.unset
        platform.aiSummaryService = AISummaryService(
            streamSummary: { _, _, _, credential in
                credentials.withValue { $0.append(credential) }
                return AsyncThrowingStream { continuation in
                    continuation.yield("第一段")
                    continuation.finish()
                }
            }
        )
        let generator = makeAssembly(platform: platform).makeAISummaryGenerator()
        let secret = SharedCapabilities.SecretText(value: "fake-credential")
        let emitter = RecordingAISummaryEmitter()

        // When
        _ = try await generator.generate(
            request: SharedCapabilities.AISummaryRequest(
                prompt: "整理訂單",
                providerId: "anthropic",
                model: "claude-haiku-5-5",
                credential: SharedCapabilities.AICredential(
                    type: .ACCESS_TOKEN,
                    secret: secret
                )
            ),
            emitter: emitter
        )

        // Then
        #expect(generator.isAvailable())
        #expect(emitter.received == ["第一段"])
        #expect(credentials.value == [.accessToken("fake-credential")])
        #expect(secret.reveal() == "fake-credential")
    }

    /// 驗證偏好儲存的能力讀寫交給組裝的儲存，並回報 `UserDefaults` 的變更
    @Test("偏好儲存讀寫交給組裝的儲存")
    func makePreferenceStorage_指定儲存_讀寫指定的儲存() async {
        // Given
        var platform = AppPlatform.unset
        platform.userDefaultsStore = MockUserDefaultsStore()
        let storage = KotlinReference(makeAssembly(platform: platform).makePreferenceStorage())
        let emitter = KotlinReference(RecordingPreferenceChangeEmitter())
        var changes = emitter.object.changes.makeAsyncIterator()

        // When
        storage.object.setString(key: "settings.defaultCurrency", value: "USD")
        storage.object.setBoolean(key: "settings.useAiSummary", value: true)
        storage.object.setDouble(key: "settings.monthlyProfitGoalTwd", value: 5)
        let currency = storage.object.string(key: "settings.defaultCurrency")
        let isAIEnabled = storage.object.boolean(key: "settings.useAiSummary")
        let goal = storage.object.double(key: "settings.monthlyProfitGoalTwd")
        let hasLanguage = storage.object.hasValue(key: "settings.language")
        let task = Task {
            try await storage.object.observeExternalChanges(emitter: emitter.object)
        }
        let initial: Void? = await changes.next()
        task.cancel()
        _ = await task.result

        // Then
        #expect(initial != nil)
        #expect(currency == "USD")
        #expect(isAIEnabled)
        #expect(goal == 5)
        #expect(!hasLanguage)
    }

    /// 驗證本機驗證與曆法的能力使用交給組裝的服務、系統語言與曆法
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("本機驗證與曆法使用交給組裝的服務與曆法")
    func makeDeviceCapabilities_指定服務與曆法_使用指定的內容() async throws {
        // Given
        var platform = AppPlatform.unset
        platform.calendar.timeZone = try #require(TimeZone(identifier: "Asia/Taipei"))
        platform.locale = Locale(identifier: "en")
        let reasons = LockedValue<[String]>([])
        platform.biometricAuthService = BiometricAuthService(
            isAvailable: { true },
            authenticate: { reason in
                reasons.withValue { $0.append(reason) }
                return .success
            },
            biometryType: { .touchID }
        )
        let assembly = makeAssembly(platform: platform)
        let biometrics = assembly.makeBiometricAuthenticator()

        // When
        let result = try await biometrics.authenticate(purpose: .UNLOCK_APP)
        let isAvailable = biometrics.isAvailable()
        let kind = biometrics.biometryKind()
        let calendarSettings = assembly.makeLedgerCalendarSource().current()

        // Then
        #expect(isAvailable)
        #expect(kind == .FINGERPRINT)
        #expect(result == .SUCCESS)
        #expect(reasons.value == ["Authenticate to unlock the app"])
        #expect(calendarSettings.timeZoneId == "Asia/Taipei")
    }

    /// 驗證行事曆提醒與系統設定的能力呼叫交給組裝的服務
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("行事曆提醒與系統設定呼叫交給組裝的服務")
    func makeCalendarCapabilities_指定服務_呼叫指定的服務() async throws {
        // Given
        let calls = EventLog()
        let opened = Signal()
        var platform = AppPlatform.unset
        platform.calendarReminderService = CalendarReminderService(
            currentAccess: { .granted },
            requestAccess: { .restricted },
            addReminder: { title, _, _ in
                calls.append(title)
                return "event-1"
            },
            removeReminder: { calls.append($0) }
        )
        platform.openSettingsService = OpenSettingsService(open: { opened.send() })
        let assembly = makeAssembly(platform: platform)
        let scheduler = KotlinReference(assembly.makeCalendarReminderScheduler())

        // When
        let access = scheduler.object.access()
        let requested = try await scheduler.object.requestAccess()
        _ = try await scheduler.object.addReminder(
            reminder: SharedCapabilities.CalendarReminder(
                campaignId: "C1",
                campaignName: "四月團",
                dayStartEpochMillis: 0,
                alarmMinuteOfDay: 540
            )
        )
        _ = try await scheduler.object.removeReminder(
            campaignId: "C1",
            eventIdentifier: "event-1"
        )
        assembly.makeSystemSettingsOpener().open()
        await opened.wait()

        // Then
        #expect(access == .GRANTED)
        #expect(requested == .RESTRICTED)
        #expect(calls.events == ["「四月團」訂購提醒", "event-1"])
    }

    // spectra-scenario: telemetry-transparency / Allowing starts collection at once
    // spectra-scenario: telemetry-transparency / Changing the choice in settings applies at once
    /// 驗證只有同意時請組裝的遙測服務開始收集，還沒選擇和不同意都是停止收集
    ///
    /// - Parameters:
    ///   - consent: 使用者的選擇
    ///   - expected: 預期是否收集
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test(
        "收集紀錄的選擇交給組裝的遙測服務",
        arguments: [
            (.undecided, false), (.granted, true), (.denied, false),
        ] as [(TelemetryConsent, Bool)]
    )
    func makeTelemetryCollector_指定服務_套用選擇(
        consent: TelemetryConsent,
        expected: Bool
    ) async throws {
        // Given
        let changes = LockedValue<[Bool]>([])
        var platform = AppPlatform.unset
        platform.telemetryService.setCollectionAllowed = { isAllowed in
            changes.withValue { $0.append(isAllowed) }
        }
        let collector = makeAssembly(platform: platform).makeTelemetryCollector()

        // When
        try await collector.applyConsent(consent: consent.shared)

        // Then
        #expect(changes.value == [expected])
    }

    /// 驗證環境事件的能力回報前景訊號與交給組裝的重大時間變更服務
    @Test("環境事件回報前景訊號與重大時間變更")
    func makeEnvironmentEvents_指定服務_回報兩種事件() async {
        // Given
        let subscribed = Signal()
        let (timeChanges, timeContinuation) = AsyncStream.makeStream(of: Void.self)
        var platform = AppPlatform.unset
        platform.significantTimeChangeService = SignificantTimeChangeService(
            changes: {
                subscribed.send()
                return timeChanges
            }
        )
        let events = KotlinReference(makeAssembly(platform: platform).makeEnvironmentEvents())
        let emitter = KotlinReference(RecordingEnvironmentEventEmitter())
        var received = emitter.object.events.makeAsyncIterator()

        // When
        let task = Task { try await events.object.observe(emitter: emitter.object) }
        // 前景訊號比重大時間變更先訂閱
        await subscribed.wait()
        foregroundSignal.send()
        let foregroundEvent: Void? = await received.next()
        timeContinuation.yield(())
        let timeChangeEvent: Void? = await received.next()
        task.cancel()
        _ = await task.result

        // Then
        #expect(foregroundEvent != nil)
        #expect(timeChangeEvent != nil)
    }
}

// MARK: - Private Method

private extension PlatformBindingsAssemblyTests {

    /// 以指定的系統功能建立組裝
    ///
    /// - Parameters:
    ///   - platform: 系統功能與系統值
    ///   - currencyMetadata: 之後才放進來的幣別主檔服務
    /// - Returns: 使用這個測試的前景訊號的組裝
    func makeAssembly(
        platform: AppPlatform,
        currencyMetadata: DeferredCurrencyMetadata = DeferredCurrencyMetadata()
    ) -> PlatformBindingsAssembly {
        PlatformBindingsAssembly(
            platform: platform,
            currencyMetadata: currencyMetadata,
            foregroundSignal: foregroundSignal
        )
    }
}
