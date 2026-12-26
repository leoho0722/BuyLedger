//
//  PlatformBindingsAssemblyTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `PlatformBindingsAssembly` 把各能力接到目前註冊的依賴
@Suite(.timeLimit(.minutes(1)))
struct PlatformBindingsAssemblyTests {

    // MARK: - Properties

    /// 回到前景的訊號
    private let foregroundSignal = AppForegroundSignal()

    /// 驗證建立平台功能時不取用任何依賴；沒有覆寫的依賴一取用就會讓測試失敗
    @Test("建立平台功能時不取用任何依賴")
    func makeBindings_沒有覆寫依賴_建立成功() {
        // Given
        let assembly = PlatformBindingsAssembly(foregroundSignal: foregroundSignal)

        // When
        let bindings = assembly.makeBindings()

        // Then
        #expect(bindings.aiSummary.generator.isAvailable())
    }

    /// 驗證匯率與幣別清單的能力呼叫目前註冊的服務
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("匯率與幣別清單呼叫目前註冊的服務")
    func makeNetworkCapabilities_覆寫依賴_呼叫覆寫的服務() async throws {
        // Given
        let assembly = PlatformBindingsAssembly(foregroundSignal: foregroundSignal)
        let calls = EventLog()

        // When
        let codes = try await withDependencies {
            $0.exchangeRateService = ExchangeRateService(fetchLatest: { base throws(APIError) in
                calls.append("fetchLatest:\(base.rawValue)")
                return FxRateSnapshot(date: Date(timeIntervalSince1970: 0), base: base, rates: [:])
            })
            $0.currencyMetadataService = CurrencyMetadataService(
                fetchCodes: { () throws(CurrencyMetadataServiceError) in [.jpy] },
                refreshIfStale: { _ throws(CurrencyMetadataServiceError) in
                    calls.append("refreshIfStale")
                    return true
                }
            )
        } operation: {
            _ = try await assembly.makeExchangeRateProvider().fetchLatest(baseCurrencyCode: "JPY")
            let catalog = assembly.makeCurrencyCatalogProvider()
            _ = try await catalog.refreshIfStale(maxAgeSeconds: 0)
            return try await catalog.cachedCodes()
        }

        // Then
        #expect(codes == ["JPY"])
        #expect(calls.events == ["fetchLatest:JPY", "refreshIfStale"])
    }

    /// 驗證 AI 摘要與內建金鑰的能力呼叫目前註冊的服務與設定來源
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("AI 摘要與內建金鑰呼叫目前註冊的依賴")
    func makeAiCapabilities_覆寫依賴_呼叫覆寫的服務() async throws {
        // Given
        let assembly = PlatformBindingsAssembly(foregroundSignal: foregroundSignal)
        let configurationStore = MockAppConfigurationStore()
        configurationStore.stringResult = ["ANTHROPIC_API_KEY": "sk-test"]
        let emitter = RecordingAiSummaryEmitter()

        // When
        let key = try await withDependencies {
            $0.appConfigurationStore = configurationStore
            $0.aiSummaryService = AISummaryService(
                streamSummary: { _, _, _, apiKey in
                    AsyncThrowingStream { continuation in
                        continuation.yield(apiKey)
                        continuation.finish()
                    }
                }
            )
        } operation: {
            let secret = try #require(
                assembly.makeCredentialReader().read(name: "ANTHROPIC_API_KEY")
            )
            let generator = assembly.makeAiSummaryGenerator()
            #expect(generator.isAvailable())
            _ = try await generator.generate(
                request: SharedCapabilities.AiSummaryRequest(
                    prompt: "整理訂單",
                    providerId: "anthropic",
                    model: "claude-haiku-5-5",
                    apiKey: secret
                ),
                emitter: emitter
            )
            return secret.reveal()
        }

        // Then
        #expect(key == "sk-test")
        #expect(emitter.received == ["sk-test"])
    }

    /// 驗證偏好儲存的能力讀寫目前註冊的儲存，並回報 `UserDefaults` 的變更
    @Test("偏好儲存讀寫目前註冊的儲存")
    func makePreferenceStorage_覆寫依賴_讀寫覆寫的儲存() async {
        // Given
        let assembly = PlatformBindingsAssembly(foregroundSignal: foregroundSignal)
        let store = MockUserDefaultsStore()

        // When
        await withDependencies {
            $0.userDefaultsStore = store
        } operation: {
            let storage = KotlinReference(assembly.makePreferenceStorage())
            storage.object.setString(key: "settings.defaultCurrency", value: "USD")
            storage.object.setBoolean(key: "settings.useAiSummary", value: true)
            storage.object.setDouble(key: "settings.monthlyProfitGoalTwd", value: 5)
            let currency = storage.object.string(key: "settings.defaultCurrency")
            let isAiEnabled = storage.object.boolean(key: "settings.useAiSummary")
            let goal = storage.object.double(key: "settings.monthlyProfitGoalTwd")
            let hasLanguage = storage.object.hasValue(key: "settings.language")
            let emitter = KotlinReference(RecordingPreferenceChangeEmitter())
            var changes = emitter.object.changes.makeAsyncIterator()
            let task = Task {
                try await storage.object.observeExternalChanges(emitter: emitter.object)
            }
            let initial: Void? = await changes.next()
            task.cancel()
            _ = await task.result
            #expect(initial != nil)
            #expect(currency == "USD")
            #expect(isAiEnabled)
            #expect(goal == 5)
            #expect(!hasLanguage)
        }
    }

    /// 驗證本機驗證與曆法的能力呼叫目前註冊的依賴
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("本機驗證與曆法呼叫目前註冊的依賴")
    func makeDeviceCapabilities_覆寫依賴_呼叫覆寫的依賴() async throws {
        // Given
        let assembly = PlatformBindingsAssembly(foregroundSignal: foregroundSignal)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Taipei"))
        let injectedCalendar = calendar

        // When
        try await withDependencies {
            $0.calendar = injectedCalendar
            $0.biometricAuthService = BiometricAuthService(
                isAvailable: { true },
                authenticate: { _ in .success },
                biometryType: { .touchID }
            )
        } operation: {
            let biometrics = assembly.makeBiometricAuthenticator()
            let result = try await biometrics.authenticate(reason: "解鎖")
            let isAvailable = biometrics.isAvailable()
            let kind = biometrics.biometryKind()
            let calendarSettings = assembly.makeLedgerCalendarSource().current()
            #expect(isAvailable)
            #expect(kind == .TOUCH_ID)
            #expect(result == .SUCCESS)
            #expect(calendarSettings.timeZoneId == "Asia/Taipei")
        }
    }

    /// 驗證行事曆提醒與系統設定的能力呼叫目前註冊的服務
    ///
    /// - Throws: 能力呼叫失敗時丟出錯誤
    @Test("行事曆提醒與系統設定呼叫目前註冊的服務")
    func makeCalendarCapabilities_覆寫依賴_呼叫覆寫的服務() async throws {
        // Given
        let assembly = PlatformBindingsAssembly(foregroundSignal: foregroundSignal)
        let calls = EventLog()
        let opened = Signal()

        // When
        let results = try await withDependencies {
            $0.calendarReminderService = CalendarReminderService(
                currentAccess: { .restricted },
                requestAccess: { .granted },
                addReminder: { title, _, _ in
                    calls.append(title)
                    return "event-1"
                },
                removeReminder: { calls.append($0) }
            )
            $0.openSettingsService = OpenSettingsService(open: { opened.send() })
        } operation: {
            let scheduler = KotlinReference(assembly.makeCalendarReminderScheduler())
            let access = scheduler.object.access()
            let requested = try await scheduler.object.requestAccess()
            _ = try await scheduler.object.addReminder(
                reminder: SharedCapabilities.CalendarReminder(
                    campaignName: "四月團",
                    dayStartEpochMillis: 0,
                    alarmMinuteOfDay: 540
                )
            )
            _ = try await scheduler.object.removeReminder(eventIdentifier: "event-1")
            assembly.makeSystemSettingsOpener().open()
            await opened.wait()
            return [access, requested]
        }

        // Then
        #expect(results == [.RESTRICTED, .GRANTED])
        #expect(calls.events == ["「四月團」訂購提醒", "event-1"])
    }

    /// 驗證環境事件的能力回報前景訊號與目前註冊的重大時間變更服務
    @Test("環境事件回報前景訊號與重大時間變更")
    func makeEnvironmentEvents_覆寫依賴_回報兩種事件() async {
        // Given
        let assembly = PlatformBindingsAssembly(foregroundSignal: foregroundSignal)
        let subscribed = Signal()
        let (timeChanges, timeContinuation) = AsyncStream.makeStream(of: Void.self)

        // When
        let received = await withDependencies {
            $0.significantTimeChangeService = SignificantTimeChangeService(changes: {
                subscribed.send()
                return timeChanges
            })
        } operation: {
            let events = KotlinReference(assembly.makeEnvironmentEvents())
            let emitter = KotlinReference(RecordingEnvironmentEventEmitter())
            var names = emitter.object.events.makeAsyncIterator()
            let task = Task { try await events.object.observe(emitter: emitter.object) }
            // 前景訊號比重大時間變更先訂閱
            await subscribed.wait()
            foregroundSignal.send()
            let first = await names.next()
            timeContinuation.yield(())
            let second = await names.next()
            task.cancel()
            _ = await task.result
            return [first, second]
        }

        // Then
        #expect(received == ["FOREGROUND", "SIGNIFICANT_TIME_CHANGE"])
    }
}
