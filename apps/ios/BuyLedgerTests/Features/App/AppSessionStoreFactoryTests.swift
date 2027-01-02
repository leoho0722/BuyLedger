//
//  AppSessionStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `AppSessionStoreFactory` 的單元測試，以真正的共用 Store 驗證啟動、解鎖與帳本不能使用時的處置
///
/// - Note: 畫面的值沒有到達預期時不會停止等待，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct AppSessionStoreFactoryTests {

    // MARK: - Properties

    /// 帳本毀損的開啟結果
    private let damagedResult = MockLaunchLedger.Result.failed(reasonName: "DAMAGED")

    /// 帳本毀損的阻擋畫面，還沒選過處置
    private let damagedViewState = LedgerFailureViewState(
        reason: .damaged,
        actions: [.retry, .moveAside]
    )

    /// 驗證建立後只要求準備一次，準備完成之前不能顯示主內容
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("建立後開始準備，完成之後主內容才能出現")
    func make_準備到完成_依序改變階段() async throws {
        // Given
        let canStart = Signal()
        try await withSession(waitUntilReady: { await canStart.wait() }) { host, ledger in
            let initial = host.viewState

            // When
            canStart.send()
            await host.waitUntil { $0.phase == .ready }

            // Then
            #expect(initial.phase == .checking)
            #expect(!host.viewState.showsLockScreen)
            #expect(ledger.calls == ["openAndCheck", "cleanUpPhotos"])
        }
    }

    // spectra-scenario: persistence-failure-recovery / A damaged ledger
    /// 驗證帳本不能使用時顯示原因與處置，不顯示主內容
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("帳本不能使用時顯示原因")
    func make_帳本不能使用_顯示原因() async throws {
        try await withSession(openResult: damagedResult) { host, ledger in
            // When
            await host.waitUntil { $0.phase != .checking }

            // Then
            #expect(host.viewState.phase == .blocked(damagedViewState))
            #expect(ledger.calls == ["openAndCheck"])
        }
    }

    // spectra-scenario: app-lock / Protection on locks and authenticates
    /// 驗證啟用保護時一開始就鎖住，回到前景才驗證，理由使用系統語言
    ///
    /// - Parameters:
    ///   - localeIdentifier: 系統語言
    ///   - expectedReason: 預期傳給系統驗證的理由
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test(
        "啟用保護時先鎖住，回到前景以系統語言的理由驗證",
        arguments: [
            ("zh-Hant", "驗證身份以解鎖 App"),
            ("en", "Authenticate to unlock the app"),
        ]
    )
    func send_啟用保護後回到前景_以系統語言的理由驗證(
        localeIdentifier: String,
        expectedReason: String
    ) async throws {
        // Given
        let reasons = EventLog()
        try await withSession(
            isProtected: true,
            locale: Locale(identifier: localeIdentifier),
            authenticate: { reason in
                reasons.append(reason)
                return .success
            }
        ) { host, _ in
            await host.waitUntil { $0.phase == .ready }
            // `await` 之後才在 `#expect` 讀這個欄位時，展開後的程式會讀到錯的值，所以先取出
            let wasLocked = host.viewState.showsLockScreen

            // When
            host.send(
                AppSessionIntent.ScenePhaseChanged(phase: AppScenePhase.active.sharedScenePhase)
            )
            await host.waitUntil { !$0.showsLockScreen }

            // Then
            #expect(wasLocked)
            #expect(reasons.events == [expectedReason])
        }
    }

    /// 驗證沒有通過時維持鎖定並說明，再按一次解鎖而且通過之後才顯示主內容
    ///
    /// - Parameter firstResult: 第一次驗證的結果
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test(
        "驗證沒有通過時維持鎖定，再試一次通過才解鎖",
        arguments: [BiometricAuthService.AuthenticationResult.failure, .cancelled]
    )
    func send_驗證沒有通過_維持鎖定並可以再試(
        firstResult: BiometricAuthService.AuthenticationResult
    ) async throws {
        // Given
        let attempts = EventLog()
        try await withSession(
            isProtected: true,
            authenticate: { _ in
                attempts.append("驗證")
                return attempts.events.count == 1 ? firstResult : .success
            }
        ) { host, _ in
            await host.waitUntil { $0.phase == .ready }

            // When
            host.send(
                AppSessionIntent.ScenePhaseChanged(phase: AppScenePhase.active.sharedScenePhase)
            )
            await host.waitUntil { $0.lock.hasFailedAuthentication }
            // `await` 之後才在 `#expect` 讀這兩個欄位時，展開後的程式會讀到錯的值，所以先取出
            let wasLocked = host.viewState.showsLockScreen
            let wasAuthenticating = host.viewState.lock.isAuthenticating
            host.send(AppSessionIntent.UnlockRequested.shared)
            await host.waitUntil { !$0.showsLockScreen }

            // Then
            #expect(wasLocked)
            #expect(!wasAuthenticating)
            #expect(!host.viewState.lock.hasFailedAuthentication)
            #expect(attempts.events.count == 2)
        }
    }

    // spectra-scenario: persistence-failure-recovery / Retrying after the cause is gone
    /// 驗證只是重試時，鎖定中也直接重新開啟帳本，不要求驗證
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("鎖定中重試不需要解鎖")
    func send_鎖定中重試_直接重新開啟() async throws {
        // Given
        let attempts = EventLog()
        try await withSession(
            openResult: damagedResult,
            isProtected: true,
            authenticate: { _ in
                attempts.append("驗證")
                return .success
            }
        ) { host, ledger in
            await host.waitUntil { $0.phase == .blocked(damagedViewState) }
            ledger.setOpenResult(.usable)

            // When
            host.send(AppSessionIntent.ResolutionSelected(code: "retry"))
            await host.waitUntil { $0.phase == .ready }

            // Then
            #expect(ledger.calls == ["openAndCheck", "openAndCheck", "cleanUpPhotos"])
            #expect(ledger.moveTargets.isEmpty)
            #expect(attempts.events.isEmpty)
        }
    }

    // spectra-scenario: app-lock / Moving the ledger aside while protection is on
    /// 驗證鎖定時移開帳本要先確認再解鎖，兩者都通過之後才移開一次
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("鎖定時移開帳本，確認並解鎖後才執行一次")
    func send_鎖定時移開帳本_確認並解鎖後執行一次() async throws {
        // Given
        let attempts = EventLog()
        try await withSession(
            openResult: damagedResult,
            isProtected: true,
            authenticate: { _ in
                attempts.append("驗證")
                return .success
            }
        ) { host, ledger in
            await host.waitUntil { $0.phase == .blocked(damagedViewState) }

            // When
            host.send(AppSessionIntent.ResolutionSelected(code: "moveAside"))
            let confirming = host.viewState.phase
            let attemptsBeforeConfirmation = attempts.events
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            await host.waitUntil { $0.phase == .ready }

            // Then
            #expect(confirming == .blocked(makeDamagedViewState { $0.isConfirming = true }))
            #expect(attemptsBeforeConfirmation.isEmpty)
            #expect(attempts.events.count == 1)
            #expect(ledger.moveTargets.count == 1)
        }
    }

    // spectra-scenario: app-lock / Moving the ledger aside while protection is on
    /// 驗證鎖定時移開帳本，沒有通過驗證就不執行，並在阻擋畫面說明
    ///
    /// - Parameter result: 驗證的結果
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test(
        "移開帳本沒有通過驗證時不執行",
        arguments: [BiometricAuthService.AuthenticationResult.failure, .cancelled]
    )
    func send_移開帳本但沒有通過驗證_不執行並說明(
        result: BiometricAuthService.AuthenticationResult
    ) async throws {
        try await withSession(
            openResult: damagedResult,
            isProtected: true,
            authenticate: { _ in result }
        ) { host, ledger in
            // Given
            let expected = makeDamagedViewState { $0.hasFailedUnlock = true }
            await host.waitUntil { $0.phase == .blocked(damagedViewState) }

            // When
            host.send(AppSessionIntent.ResolutionSelected(code: "moveAside"))
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            await host.waitUntil { $0.phase == .blocked(expected) }

            // Then
            #expect(ledger.calls == ["openAndCheck"])
        }
    }

    // spectra-scenario: app-lock / Protection stays on without a device screen lock
    /// 驗證鎖定時裝置沒有設定密碼，移開帳本不執行也不要求系統驗證，阻擋畫面說明要先設定
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("裝置沒有設定密碼時不執行並說明要先設定")
    func send_移開帳本但裝置沒有設定密碼_不執行並說明要先設定() async throws {
        // Given
        let attempts = EventLog()
        try await withSession(
            openResult: damagedResult,
            isProtected: true,
            isAuthenticationAvailable: false,
            authenticate: { _ in
                attempts.append("驗證")
                return .success
            }
        ) { host, ledger in
            let expected = makeDamagedViewState {
                $0.hasFailedUnlock = true
                $0.isScreenLockMissing = true
            }
            await host.waitUntil { $0.phase == .blocked(damagedViewState) }

            // When
            host.send(AppSessionIntent.ResolutionSelected(code: "moveAside"))
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            await host.waitUntil { $0.phase == .blocked(expected) }

            // Then
            #expect(host.viewState.lock.isScreenLockMissing)
            #expect(ledger.calls == ["openAndCheck"])
            #expect(attempts.events.isEmpty)
        }
    }

    /// 驗證詢問要不要移開帳本時取消，回到原本的選擇，不移開也不要求驗證
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("取消確認時回到阻擋畫面")
    func send_取消移開帳本_回到阻擋畫面() async throws {
        try await withSession(openResult: damagedResult) { host, ledger in
            // Given
            await host.waitUntil { $0.phase == .blocked(damagedViewState) }

            // When
            host.send(AppSessionIntent.ResolutionSelected(code: "moveAside"))
            let confirming = host.viewState.phase
            host.send(AppSessionIntent.ConfirmationCancelled.shared)

            // Then
            #expect(confirming == .blocked(makeDamagedViewState { $0.isConfirming = true }))
            #expect(host.viewState.phase == .blocked(damagedViewState))
            #expect(ledger.calls == ["openAndCheck"])
        }
    }

    // spectra-scenario: persistence-failure-recovery / The directory could not be moved
    /// 驗證移開沒有做完時說明下次會接著做，再選一次並做完後才顯示主內容
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("移開沒有做完時說明，再選一次後可以使用")
    func send_移開沒有做完_說明並可以再選一次() async throws {
        try await withSession(
            openResult: damagedResult,
            moveResults: [.directoryNotMoved]
        ) { host, ledger in
            // Given
            let expected = makeDamagedViewState {
                $0.hasUnfinishedMove = true
                $0.hasFailedResolution = true
            }
            await host.waitUntil { $0.phase == .blocked(damagedViewState) }

            // When
            host.send(AppSessionIntent.ResolutionSelected(code: "moveAside"))
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            await host.waitUntil { $0.phase == .blocked(expected) }
            host.send(AppSessionIntent.ResolutionSelected(code: "moveAside"))
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            await host.waitUntil { $0.phase == .ready }

            // Then
            #expect(ledger.moveTargets.count == 2)
        }
    }

    /// 驗證 Preview 使用的內容固定可以顯示主內容，送出意圖也不改變
    @Test("Preview 的內容固定可以顯示主內容")
    func previewValue_送出意圖_內容不變() {
        // Given
        let handle = AppSessionStoreFactory.previewValue.make()

        // When
        handle.host.send(
            AppSessionIntent.ScenePhaseChanged(phase: AppScenePhase.background.sharedScenePhase)
        )

        // Then
        #expect(handle.host.viewState == .sample)
    }
}

// MARK: - Nested Types

private extension AppSessionStoreFactoryTests {

    /// 共用 Store 收到的意圖
    typealias AppSessionIntent = SharedPresentation.session.AppSessionIntent
}

// MARK: - Private Method

private extension AppSessionStoreFactoryTests {

    /// 以帳本的替身與真正的共用 Store 執行測試，結束時關閉並刪除暫存目錄
    ///
    /// - Parameters:
    ///   - openResult: 開啟並檢查帳本的結果，預設可以使用
    ///   - moveResults: 每次移開帳本依序回報的結果；用完之後都是已經移開
    ///   - waitUntilReady: 等到可以開始開啟帳本，預設立刻開始
    ///   - isProtected: 是否啟用 App 鎖定
    ///   - isAuthenticationAvailable: 裝置能不能進行本機驗證，預設可以
    ///   - locale: 系統語言
    ///   - authenticate: 系統驗證的行為，預設成功
    ///   - body: 使用宿主與帳本替身的測試
    /// - Throws: 建立暫存目錄、`body`、關閉共用物件或刪除目錄失敗時丟出錯誤
    func withSession(
        openResult: MockLaunchLedger.Result = .usable,
        moveResults: [MockLaunchLedger.MoveResult] = [],
        waitUntilReady: @escaping LedgerLaunchPreparer.WaitUntilReady = {},
        isProtected: Bool = false,
        isAuthenticationAvailable: Bool = true,
        locale: Locale = Locale(identifier: "zh-Hant"),
        authenticate: @escaping BiometricAuthService.Authenticate = { _ in .success },
        _ body: (AppSessionStoreFactory.Host, MockLaunchLedger) async throws -> Void
    ) async throws {
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: directory.configuration(),
                bindings: makeBindings(
                    isProtected: isProtected,
                    isAuthenticationAvailable: isAuthenticationAvailable,
                    locale: locale,
                    authenticate: authenticate
                )
            )
        )
        let bench = try LaunchTestBench(
            ledger: MockLaunchLedger(openResult: openResult, moveResults: moveResults)
        )
        let factory = AppSessionStoreFactory(
            environment: environment,
            preparer: bench.launch(waitUntilReady: waitUntilReady).preparer.object
        )
        let handle = factory.make()
        try await body(handle.host, bench.ledger.object)
        _ = handle.close()
        try await environment.object.close()
        try directory.remove()
        try bench.remove()
    }

    /// 建立只有偏好儲存與本機驗證使用正式實作的平台功能，其餘是固定內容的替身
    ///
    /// - Parameters:
    ///   - isProtected: 是否啟用 App 鎖定
    ///   - isAuthenticationAvailable: 裝置能不能進行本機驗證
    ///   - locale: 系統語言
    ///   - authenticate: 系統驗證的行為
    /// - Returns: 不連網也不讀寫真正 `UserDefaults` 的平台功能
    func makeBindings(
        isProtected: Bool,
        isAuthenticationAvailable: Bool,
        locale: Locale,
        authenticate: @escaping BiometricAuthService.Authenticate
    ) -> IosPlatformBindings {
        let defaultsStore = MockUserDefaultsStore()
        var snapshot = SettingsSnapshot()
        snapshot.isAppLockEnabled = isProtected
        snapshot.telemetryConsent = .denied
        SettingsService(userDefaultsStore: defaultsStore).save(snapshot)
        let biometrics = BiometricAuthService(
            isAvailable: { isAuthenticationAvailable },
            authenticate: authenticate,
            biometryType: { .faceID }
        )
        return IosPlatformBindings(
            storeFaultReporter: RecordingStoreFaultReporter(),
            network: IosNetworkBindings(
                exchangeRates: MockExchangeRateProvider(),
                currencyCatalog: MockCurrencyCatalogProvider(),
                backendAI: MockBackendAIService()
            ),
            aiSummary: IosAISummaryBindings(
                generator: MockAISummaryGenerator(),
                userCredentials: SharedSecureCredentialStorage(makeStore: { MockCredentialStore() })
            ),
            device: IosDeviceBindings(
                preferences: SharedPreferenceStorage(
                    makeStore: { defaultsStore },
                    notificationCenter: NotificationCenter()
                ),
                biometrics: SharedBiometricAuthenticator(locale: locale) { biometrics },
                calendar: MockLedgerCalendarSource(),
                environmentEvents: MockAppEnvironmentEvents(),
                calendarReminders: MockCalendarReminderScheduler(),
                systemSettings: MockSystemSettingsOpener(),
                telemetry: MockTelemetryCollector()
            )
        )
    }

    /// 帳本毀損的阻擋畫面，調整成要驗證的狀況
    ///
    /// - Parameter adjust: 調整的內容
    /// - Returns: 調整後的值
    func makeDamagedViewState(
        _ adjust: (inout LedgerFailureViewState) -> Void
    ) -> LedgerFailureViewState {
        var viewState = damagedViewState
        adjust(&viewState)
        return viewState
    }
}
