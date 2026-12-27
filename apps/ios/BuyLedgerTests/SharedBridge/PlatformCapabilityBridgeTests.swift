//
//  PlatformCapabilityBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// 共用的畫面 Store 經由 Swift 的平台能力實作運作
///
/// - Note: 狀態沒有到達預期的值時串流不會結束，以時間上限讓測試失敗
@Suite(.timeLimit(.hangLimit))
struct PlatformCapabilityBridgeTests {

    // spectra-scenario: shared-presentation-store / Cancelling an AI summary
    /// 驗證關閉摘要畫面會取消 Swift 端的請求，之後摘要文字不再改變
    ///
    /// - Throws: 暫存目錄建立、讀取狀態、關閉環境或刪除目錄失敗時丟出錯誤
    @Test("關閉摘要畫面會取消 Swift 端的請求，文字不再改變")
    @MainActor
    func makeAiSummaryStore_關閉畫面_取消請求() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let terminated = Signal()
        let service = AISummaryService(
            streamSummary: { _, _, _, _ in
                AsyncThrowingStream { continuation in
                    continuation.onTermination = { _ in terminated.send() }
                    continuation.yield("第一段")
                }
            }
        )
        let bindings = makeBindings(
            aiSummary: IosAiSummaryBindings(
                generator: SharedAiSummaryGenerator { service },
                userCredentials: SharedSecureCredentialStorage(makeStore: { MockCredentialStore() })
            )
        )
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: directory.configuration(),
                bindings: bindings
            )
        )
        let store = KotlinReference(
            environment.object.makeAiSummaryStore(
                prompt: "整理訂單",
                providerId: "anthropic",
                chosenModel: "claude-haiku-5-5"
            )
        )
        try await waitForSummary("第一段", of: store)

        // When
        store.object.send(intent: SharedPresentation.aisummary.AiSummaryIntent.CloseTapped.shared)
        await terminated.wait()
        let outputs = store.object.takeOutputs()

        // Then
        #expect(outputs.count == 1)
        for output in outputs {
            guard case .closeRequested = output.sealedType() else {
                Issue.record("收到的不是關閉要求")
                continue
            }
        }
        #expect(store.object.currentState().summaryText == "第一段")
        store.object.close()
        try await environment.object.close()
        try directory.remove()
    }

    // spectra-scenario: shared-presentation-store / Changing the default currency
    /// 驗證設定頁的修改經 Swift 實作寫進偏好儲存，鍵名與值和原本的設定服務相同
    ///
    /// - Throws: 暫存目錄建立、讀取狀態、等待寫入、關閉環境或刪除目錄失敗時丟出錯誤
    @Test("設定頁的修改經 Swift 實作寫進偏好儲存")
    @MainActor
    func makeSettingsStore_修改設定_寫進偏好儲存() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let defaultsStore = MockUserDefaultsStore()
        let catalog = CurrencyMetadataService(
            fetchCodes: { () throws(CurrencyMetadataServiceError) in
                [CurrencyCode(rawValue: "AUD")]
            },
            refreshIfStale: { _ throws(CurrencyMetadataServiceError) in false }
        )
        let biometrics = BiometricAuthService(
            isAvailable: { true },
            authenticate: { _ in .success },
            biometryType: { .faceID }
        )
        let bindings = makeBindings(
            network: IosNetworkBindings(
                exchangeRates: StubExchangeRateProvider(),
                currencyCatalog: SharedCurrencyCatalogProvider(makeService: { catalog }),
                backendAi: StubBackendAiService()
            ),
            device: IosDeviceBindings(
                preferences: SharedPreferenceStorage(
                    makeStore: { defaultsStore },
                    notificationCenter: NotificationCenter()
                ),
                biometrics: SharedBiometricAuthenticator(
                    locale: Locale(identifier: "zh-Hant")
                ) { biometrics },
                calendar: SharedLedgerCalendarSource { Calendar(identifier: .gregorian) },
                environmentEvents: StubAppEnvironmentEvents(),
                calendarReminders: StubCalendarReminderScheduler(),
                systemSettings: StubSystemSettingsOpener(),
                telemetry: StubTelemetryCollector()
            )
        )
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: directory.configuration(),
                bindings: bindings
            )
        )
        let store = KotlinReference(
            environment.object.makeSettingsStore(
                appVersion: "3.0.0 (1)",
                legacyData: .IMPORTED
            )
        )
        try await waitForSettings(of: store) { $0.availableCurrencyCodes.contains("AUD") }

        // When
        store.object.send(
            intent: SharedPresentation.settings.SettingsIntent.DefaultCurrencySelected(code: "AUD")
        )
        store.object.send(
            intent: SharedPresentation.settings.SettingsIntent.AppLockToggled(isEnabled: true)
        )
        try await waitForSettings(of: store) { $0.preferences.isBiometricUnlockEnabled }
        try await environment.object.waitForCommits()
        store.object.send(
            intent: SharedPresentation.settings.SettingsIntent.MigrationStatusTapped.shared
        )

        // Then
        #expect(
            defaultsStore.stringSetReceivedArguments.contains {
                $0.key == "settings.defaultCurrency" && $0.value == "AUD"
            }
        )
        #expect(
            defaultsStore.boolSetReceivedArguments.contains {
                $0.key == "settings.isBiometricUnlockEnabled" && $0.value
            }
        )
        #expect(store.object.currentState().preferences.defaultCurrencyCode == "AUD")
        #expect(store.object.takeOutputs().count == 1)
        store.object.close()
        try await environment.object.close()
        try directory.remove()
    }

    /// 驗證共用程式碼交給 Swift 的三種推送物件都能呼叫，摘要片段另外確認到達畫面狀態
    ///
    /// - Throws: 暫存目錄建立、讀取狀態、關閉環境或刪除目錄失敗時丟出錯誤
    @Test("三種推送物件都能呼叫，摘要片段到達畫面狀態")
    @MainActor
    func makeSharedEnvironment_能力推送內容_呼叫推送物件() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let preferencesObserved = Signal()
        let environmentObserved = Signal()
        let bindings = makeBindings(
            aiSummary: IosAiSummaryBindings(
                generator: StubAiSummaryGenerator(push: { $0.emit(chunk: "推送的片段") }),
                userCredentials: SharedSecureCredentialStorage(makeStore: { MockCredentialStore() })
            ),
            device: IosDeviceBindings(
                preferences: InMemoryPreferenceStorage(push: { emitter in
                    emitter.emit()
                    preferencesObserved.send()
                }),
                biometrics: StubBiometricAuthenticator(),
                calendar: StubLedgerCalendarSource(),
                environmentEvents: StubAppEnvironmentEvents(push: { emitter in
                    emitter.emit(event: .FOREGROUND)
                    environmentObserved.send()
                }),
                calendarReminders: StubCalendarReminderScheduler(),
                systemSettings: StubSystemSettingsOpener(),
                telemetry: StubTelemetryCollector()
            )
        )
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: directory.configuration(),
                bindings: bindings
            )
        )
        let store = KotlinReference(
            environment.object.makeAiSummaryStore(
                prompt: "整理訂單",
                providerId: "anthropic",
                chosenModel: "claude-haiku-5-5"
            )
        )

        // When
        await preferencesObserved.wait()
        await environmentObserved.wait()
        try await waitForSummary("推送的片段", of: store)

        // Then
        #expect(store.object.currentState().summaryText == "推送的片段")
        store.object.close()
        try await environment.object.close()
        try directory.remove()
    }

    /// 驗證寫入暫存照片使用共用模組的規格，最長邊 1,600 像素，JPEG 品質 0.75
    ///
    /// - Throws: 建立資料庫或刪除目錄失敗時丟出錯誤
    @Test("暫存照片使用共用模組的規格")
    func photoNormalizationSpec_寫入暫存照片_使用共用的規格() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // When
            let spec = environment.object.photoNormalizationSpec()
            let writer = StagedPhotoWriter(environment: environment.object) { UUID(1) }

            // Then
            #expect(spec.maxPixelSize == 1_600)
            #expect(spec.jpegQuality == 0.75)
            #expect(writer.maxPixelSize == 1_600)
            #expect(writer.jpegQuality == 0.75)
        }
    }
}

// MARK: - Private Method

private extension PlatformCapabilityBridgeTests {

    /// 建立平台功能，沒有指定的部分使用固定內容的替身
    ///
    /// - Parameters:
    ///   - network: 網路相關的能力
    ///   - aiSummary: AI 摘要相關的能力
    ///   - device: 裝置相關的能力
    /// - Returns: 只記錄錯誤回報的平台功能
    func makeBindings(
        network: IosNetworkBindings = IosNetworkBindings(
            exchangeRates: StubExchangeRateProvider(),
            currencyCatalog: StubCurrencyCatalogProvider(),
            backendAi: StubBackendAiService()
        ),
        aiSummary: IosAiSummaryBindings = IosAiSummaryBindings(
            generator: StubAiSummaryGenerator(),
            userCredentials: SharedSecureCredentialStorage(makeStore: { MockCredentialStore() })
        ),
        device: IosDeviceBindings = IosDeviceBindings(
            preferences: InMemoryPreferenceStorage(),
            biometrics: StubBiometricAuthenticator(),
            calendar: StubLedgerCalendarSource(),
            environmentEvents: StubAppEnvironmentEvents(),
            calendarReminders: StubCalendarReminderScheduler(),
            systemSettings: StubSystemSettingsOpener(),
            telemetry: StubTelemetryCollector()
        )
    ) -> IosPlatformBindings {
        IosPlatformBindings(
            storeFaultReporter: RecordingStoreFaultReporter(),
            network: network,
            aiSummary: aiSummary,
            device: device
        )
    }

    /// 等到摘要畫面的文字變成指定內容
    ///
    /// - Parameters:
    ///   - text: 預期的摘要文字
    ///   - store: 摘要畫面的 Store
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    @concurrent
    func waitForSummary(
        _ text: String,
        of store: KotlinReference<SharedPresentation.aisummary.AiSummaryStoreFacade>
    ) async throws {
        let states = store.object.state.asAsyncSequence()
        for try await state in states where state.summaryText == text {
            return
        }
    }

    /// 等到設定頁的狀態符合條件
    ///
    /// - Parameters:
    ///   - store: 設定頁的 Store
    ///   - isSatisfied: 狀態是否符合
    /// - Throws: 讀取狀態串流失敗時丟出錯誤
    @concurrent
    func waitForSettings(
        of store: KotlinReference<SharedPresentation.settings.SettingsStoreFacade>,
        until isSatisfied: @Sendable (SharedPresentation.settings.SettingsState) -> Bool
    ) async throws {
        let states = store.object.state.asAsyncSequence()
        for try await state in states where isSatisfied(state) {
            return
        }
    }
}
