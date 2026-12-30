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

/// `AppSessionStoreFactory` 的單元測試，以真正的共用 Store 驗證啟動、解鎖、處置與復原 SwiftData
///
/// - Note: 畫面的值沒有到達預期時不會停止等待，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct AppSessionStoreFactoryTests {

    /// 驗證建立後只要求準備一次，準備完成之前不能顯示主內容
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("建立後開始準備，完成之後主內容才能出現")
    func make_準備到完成_依序改變階段() async throws {
        try await withSession(gate: .checking) { host, engine in
            // Given
            let initial = host.viewState

            // When
            engine.update(gate: .preparing)
            await host.waitUntil { $0.phase == .preparing }
            engine.update(gate: .ready, mode: .sharedPrimary, legacyData: .imported)
            await host.waitUntil { $0.phase == .ready }

            // Then
            #expect(initial.phase == .checking)
            #expect(initial.legacyData == .absent)
            #expect(host.viewState.legacyData == .imported)
            #expect(!host.viewState.showsLockScreen)
            #expect(engine.preparationCount == 1)
        }
    }

    /// 驗證看狀態檔就能確定不能繼續時，第一個畫面就顯示原因
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("狀態檔較新時第一個畫面就顯示原因")
    func make_狀態檔較新_第一個畫面就阻擋() async throws {
        // Given
        let block = LaunchBlock(reason: .newerState)

        // When
        try await withSession(gate: .blocked(block)) { host, _ in
            // Then
            #expect(host.viewState.phase == .blocked(LaunchBlockViewState(block: block)))
        }
    }

    /// 驗證準備之後才知道 SwiftData 打不開時，換成失敗畫面
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("準備之後才知道 SwiftData 打不開，換成失敗畫面")
    func make_準備之後SwiftData打不開_顯示失敗畫面() async throws {
        try await withSession(gate: .checking) { host, engine in
            // When
            engine.update(gate: .legacyStoreUnavailable)
            await host.waitUntil { $0.phase != .checking }

            // Then
            #expect(host.viewState.phase == .legacyStoreUnavailable(PersistenceFailureViewState()))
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
            gate: .ready,
            isProtected: true,
            locale: Locale(identifier: localeIdentifier),
            authenticate: { reason in
                reasons.append(reason)
                return .success
            }
        ) { host, _ in
            // `await` 之後才在 `#expect` 讀這兩個欄位時，展開後的程式會讀到錯的值，所以先取出
            let initialPhase = host.viewState.phase
            let wasLocked = host.viewState.showsLockScreen

            // When
            host.send(
                AppSessionIntent.ScenePhaseChanged(phase: AppScenePhase.active.sharedScenePhase)
            )
            await host.waitUntil { !$0.showsLockScreen }

            // Then
            #expect(initialPhase == .ready)
            #expect(wasLocked)
            #expect(reasons.events == [expectedReason])
        }
    }

    /// 驗證沒有通過時維持鎖定並說明，再按一次解鎖而且通過之後才顯示主內容
    ///
    /// - Parameter firstResult: 第一次驗證的結果
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("驗證沒有通過時維持鎖定，再試一次通過才解鎖", arguments: rejectedResults)
    func send_驗證沒有通過_維持鎖定並可以再試(
        firstResult: BiometricAuthService.AuthenticationResult
    ) async throws {
        // Given
        let attempts = EventLog()
        try await withSession(
            gate: .ready,
            isProtected: true,
            authenticate: { _ in
                attempts.append("驗證")
                return attempts.events.count == 1 ? firstResult : .success
            }
        ) { host, _ in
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

    /// 驗證只是重試時，鎖定中也直接交給引擎，不要求驗證
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("鎖定中重試不需要解鎖")
    func send_鎖定中重試_直接交給引擎() async throws {
        // Given
        let reason = LaunchBlockReason.insufficientSpace(requiredByteCount: 1_024)
        let attempts = EventLog()
        try await withSession(
            gate: .blocked(LaunchBlock(reason: reason)),
            isProtected: true,
            authenticate: { _ in
                attempts.append("驗證")
                return .success
            }
        ) { host, engine in
            var arrivals = engine.arrivals.makeAsyncIterator()

            // When
            host.send(resolutionSelected(.retry))
            let request = await arrivals.next()

            // Then
            #expect(request == .resolveBlock(.retry, reason: reason))
            #expect(attempts.events.isEmpty)
        }
    }

    // spectra-scenario: app-lock / A blocking screen while protection is on
    /// 驗證鎖定時改變主要來源的動作，解鎖成功之後交給引擎一次
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("鎖定時改變主要來源的動作，解鎖後交給引擎一次")
    func send_改變主要來源而且通過驗證_交給引擎一次() async throws {
        // Given
        let reason = LaunchBlockReason.legacyStoreEmpty(canRestore: true)
        let attempts = EventLog()
        try await withSession(
            gate: .blocked(LaunchBlock(reason: reason)),
            isProtected: true,
            authenticate: { _ in
                attempts.append("驗證")
                return .success
            }
        ) { host, engine in
            var arrivals = engine.arrivals.makeAsyncIterator()

            // When
            host.send(resolutionSelected(.restoreFromSharedLedger))
            let requestsBeforeUnlock = engine.requests
            let request = await arrivals.next()

            // Then
            #expect(requestsBeforeUnlock.isEmpty)
            #expect(request == .resolveBlock(.restoreFromSharedLedger, reason: reason))
            #expect(engine.requests.count == 1)
            #expect(attempts.events.count == 1)
        }
    }

    // spectra-scenario: app-lock / A blocking screen while protection is on
    /// 驗證鎖定時改變主要來源的動作，沒有通過驗證時不執行並在阻擋畫面說明
    ///
    /// - Parameter result: 驗證的結果
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("改變主要來源的動作沒有通過驗證時不執行", arguments: rejectedResults)
    func send_改變主要來源但沒有通過驗證_不執行並說明(
        result: BiometricAuthService.AuthenticationResult
    ) async throws {
        // Given
        let block = LaunchBlock(reason: .legacyStoreEmpty(canRestore: true))
        try await withSession(
            gate: .blocked(block),
            isProtected: true,
            authenticate: { _ in result }
        ) { host, engine in
            // When
            host.send(resolutionSelected(.restoreFromSharedLedger))
            await host.waitUntil { $0.phase != .blocked(LaunchBlockViewState(block: block)) }

            // Then
            #expect(
                host.viewState.phase
                    == .blocked(LaunchBlockViewState(block: block, hasFailedUnlock: true))
            )
            #expect(engine.requests.isEmpty)
        }
    }

    // spectra-scenario: app-lock / Protection stays on without a device screen lock
    /// 驗證鎖定時裝置沒有設定密碼，改變主要來源的動作不執行也不要求系統驗證，阻擋畫面說明要先設定
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("裝置沒有設定密碼時不執行並說明要先設定")
    func send_改變主要來源但裝置沒有設定密碼_不執行並說明要先設定() async throws {
        // Given
        let block = LaunchBlock(reason: .legacyStoreEmpty(canRestore: true))
        let attempts = EventLog()
        try await withSession(
            gate: .blocked(block),
            isProtected: true,
            isAuthenticationAvailable: false,
            authenticate: { _ in
                attempts.append("驗證")
                return .success
            }
        ) { host, engine in
            // When
            host.send(resolutionSelected(.restoreFromSharedLedger))
            await host.waitUntil { $0.phase != .blocked(LaunchBlockViewState(block: block)) }

            // Then
            #expect(
                host.viewState.phase == .blocked(
                    LaunchBlockViewState(
                        block: block,
                        hasFailedUnlock: true,
                        isScreenLockMissing: true
                    )
                )
            )
            #expect(host.viewState.lock.isScreenLockMissing)
            #expect(engine.requests.isEmpty)
            #expect(attempts.events.isEmpty)
        }
    }

    // spectra-scenario: primary-store-switch / The app lock comes first
    /// 驗證復原畫面鎖定時由鎖定畫面蓋住，解鎖後顯示；選擇之後才交給引擎
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("鎖定時先解鎖才看得到復原畫面")
    func make_復原畫面而且鎖定_解鎖後才顯示() async throws {
        // Given
        let block = LaunchBlock(
            reason: .legacyStoreRetired,
            legacyStore: .retired(dataThrough: EpochMilliseconds(1_000), isStored: true)
        )
        try await withSession(gate: .blocked(block), isProtected: true) { host, engine in
            let initial = host.viewState

            // When
            host.send(AppSessionIntent.UnlockRequested.shared)
            await host.waitUntil { !$0.showsLockScreen }

            // Then
            #expect(initial.showsLockScreen)
            #expect(host.viewState.phase == .blocked(LaunchBlockViewState(block: block)))
            #expect(engine.requests.isEmpty)
        }
    }

    // spectra-scenario: primary-store-switch / The shared database file is missing
    /// 驗證可能看不到部分資料的動作先詢問，取消時不執行，同意之後才帶著原因交給引擎
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("可能看不到部分資料的動作，同意之後才交給引擎")
    func send_可能看不到部分資料_同意之後才執行() async throws {
        // Given
        let block = LaunchBlock(
            reason: .sharedUnavailable(.fileMissing),
            legacyStore: .pending(orderCount: 12)
        )
        try await withSession(gate: .blocked(block)) { host, engine in
            var arrivals = engine.arrivals.makeAsyncIterator()

            // When
            host.send(resolutionSelected(.moveSharedLedgerAside))
            let confirming = host.viewState.phase
            host.send(AppSessionIntent.ConfirmationCancelled.shared)
            let dismissed = host.viewState.phase
            let requestsBeforeConfirmation = engine.requests
            host.send(resolutionSelected(.moveSharedLedgerAside))
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            let request = await arrivals.next()

            // Then
            #expect(
                confirming == .blocked(
                    LaunchBlockViewState(block: block, confirmation: .moveSharedLedgerAside)
                )
            )
            #expect(dismissed == .blocked(LaunchBlockViewState(block: block)))
            #expect(requestsBeforeConfirmation.isEmpty)
            #expect(request == .resolveBlock(.moveSharedLedgerAside, reason: block.reason))
        }
    }

    /// 驗證狀態頁解鎖後才打開，進入背景時收起；打開它不會改變資料
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("遷移狀態頁解鎖後才打開，進入背景時收起")
    func send_打開狀態頁_解鎖後打開並在進入背景時收起() async throws {
        // Given
        let block = LaunchBlock(reason: .switchNotCompleted(.backupFailed))
        let presented = AppSessionViewState.Phase.blocked(
            LaunchBlockViewState(block: block, isMigrationStatusPresented: true)
        )
        try await withSession(gate: .blocked(block), isProtected: true) { host, engine in
            // When
            host.send(AppSessionIntent.MigrationStatusRequested.shared)
            let beforeUnlock = host.viewState.phase
            await host.waitUntil { $0.phase == presented }
            host.send(
                AppSessionIntent.ScenePhaseChanged(
                    phase: AppScenePhase.background.sharedScenePhase
                )
            )

            // Then
            #expect(beforeUnlock == .blocked(LaunchBlockViewState(block: block)))
            #expect(host.viewState.phase == .blocked(LaunchBlockViewState(block: block)))
            #expect(engine.requests.isEmpty)
        }
    }

    /// 驗證從阻擋畫面選擇復原後取消，回到原本的選擇，不搬移檔案
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("選擇復原後取消，回到阻擋畫面")
    func send_選擇復原後取消_回到阻擋畫面() async throws {
        // Given
        let log = EventLog()
        try await withSession(
            gate: .blocked(backupFailedBlock),
            quarantineStore: { log.append("搬移檔案") }
        ) { host, engine in
            // When
            host.send(resolutionSelected(.recoverLegacyStore))
            let confirming = host.viewState.phase
            host.send(AppSessionIntent.ConfirmationCancelled.shared)

            // Then
            #expect(
                confirming == .blocked(
                    LaunchBlockViewState(
                        block: backupFailedBlock,
                        confirmation: .recoverLegacyStore
                    )
                )
            )
            #expect(
                host.viewState.phase
                    == .blocked(LaunchBlockViewState(block: backupFailedBlock))
            )
            #expect(log.events.isEmpty)
            #expect(engine.requests.isEmpty)
        }
    }

    // spectra-scenario: honest-state-feedback / Recovery instruction is actionable
    /// 驗證確認復原之後一直停在阻擋畫面，搬移檔案一次，完成後要求重新啟動
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("確認復原後停在阻擋畫面，搬移一次後要求重新啟動")
    func send_確認復原_停在阻擋畫面直到要求重新啟動() async throws {
        // Given
        let log = EventLog()
        let started = Signal()
        let release = Signal()
        try await withSession(
            gate: .blocked(backupFailedBlock),
            quarantineStore: {
                log.append("搬移檔案")
                started.send()
                await release.wait()
            }
        ) { host, engine in
            // When
            host.send(resolutionSelected(.recoverLegacyStore))
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            await started.wait()
            let moving = host.viewState.phase
            release.send()
            await host.waitUntil { $0.phase != moving }

            // Then
            #expect(moving == .blocked(LaunchBlockViewState(block: backupFailedBlock)))
            #expect(
                host.viewState.phase
                    == .legacyStoreUnavailable(
                        PersistenceFailureViewState(phase: .relaunchRequired)
                    )
            )
            #expect(log.events == ["搬移檔案"])
            #expect(engine.requests.isEmpty)
        }
    }

    // spectra-scenario: persistence-error-contract / The failure screen still shows a readable reason
    /// 驗證搬移失敗時在阻擋畫面說明原因，改為重試之後不再說明
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("搬移失敗時在阻擋畫面說明原因，重試之後不再說明")
    func send_復原失敗後重試_說明原因直到重試() async throws {
        // Given
        let error = PersistenceRecoveryError.directoryCreationFailed(
            underlying: TestErrors.makeUnderlyingError(message: "disk full")
        )
        let failingStore: MigrationLaunchPreparer.QuarantineStore = {
            () throws(PersistenceRecoveryError) in
            throw error
        }
        let block = backupFailedBlock
        var failedBlock = block
        failedBlock.hasFailedResolution = true
        let expectedFailure = AppSessionViewState.Phase.blocked(
            LaunchBlockViewState(
                block: failedBlock,
                recoveryFailureReason: error.localizedDescription
            )
        )
        try await withSession(
            gate: .checking,
            quarantineStore: failingStore
        ) { host, engine in
            var arrivals = engine.arrivals.makeAsyncIterator()
            let blocked = AppSessionViewState.Phase.blocked(LaunchBlockViewState(block: block))
            engine.update(gate: .blocked(block))
            await host.waitUntil { $0.phase == blocked }

            // When
            host.send(resolutionSelected(.recoverLegacyStore))
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            let moving = host.viewState.phase
            await host.waitUntil { $0.phase != moving }
            let failed = host.viewState.phase
            host.send(resolutionSelected(.retry))
            let request = await arrivals.next()
            engine.update(gate: .preparing)
            await host.waitUntil { $0.phase == .preparing }
            engine.update(gate: .blocked(block))
            await host.waitUntil { $0.phase != .preparing }

            // Then
            #expect(failed == expectedFailure)
            #expect(request == .resolveBlock(.retry, reason: block.reason))
            #expect(host.viewState.phase == blocked)
        }
    }

    // spectra-scenario: app-lock / A blocking screen while protection is on
    /// 驗證鎖定時從阻擋畫面復原 SwiftData，沒有通過驗證時不搬移檔案並說明，通過之後才搬移一次
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("鎖定時復原 SwiftData，通過驗證之後才搬移檔案")
    func send_鎖定時復原SwiftData_通過驗證才搬移檔案() async throws {
        // Given
        let block = backupFailedBlock
        let attempts = EventLog()
        let log = EventLog()
        try await withSession(
            gate: .blocked(block),
            isProtected: true,
            authenticate: { _ in
                attempts.append("驗證")
                return attempts.events.count == 1 ? .failure : .success
            },
            quarantineStore: { log.append("搬移檔案") }
        ) { host, _ in
            // When
            host.send(resolutionSelected(.recoverLegacyStore))
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            await host.waitUntil { $0.phase != .blocked(LaunchBlockViewState(block: block)) }
            let rejected = host.viewState.phase
            let movesAfterRejection = log.events
            host.send(resolutionSelected(.recoverLegacyStore))
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            await host.waitUntil {
                $0.phase
                    == .legacyStoreUnavailable(
                        PersistenceFailureViewState(phase: .relaunchRequired)
                    )
            }

            // Then
            #expect(
                rejected == .blocked(LaunchBlockViewState(block: block, hasFailedUnlock: true))
            )
            #expect(movesAfterRejection.isEmpty)
            #expect(log.events == ["搬移檔案"])
            #expect(attempts.events.count == 2)
        }
    }

    // spectra-scenario: app-lock / Continuing with an empty database while protection is on
    /// 驗證 SwiftData 打不開時沒有讀得到的內容，鎖定時復原它也不要求驗證
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("SwiftData 打不開時，鎖定中復原不需要解鎖")
    func send_鎖定時復原打不開的SwiftData_不要求驗證() async throws {
        // Given
        let attempts = EventLog()
        let log = EventLog()
        try await withSession(
            gate: .legacyStoreUnavailable,
            isProtected: true,
            authenticate: { _ in
                attempts.append("驗證")
                return .success
            },
            quarantineStore: { log.append("搬移檔案") }
        ) { host, _ in
            // When
            host.send(resolutionSelected(.recoverLegacyStore))
            host.send(AppSessionIntent.ResolutionConfirmed.shared)
            await host.waitUntil {
                $0.phase
                    == .legacyStoreUnavailable(
                        PersistenceFailureViewState(phase: .relaunchRequired)
                    )
            }

            // Then
            #expect(log.events == ["搬移檔案"])
            #expect(attempts.events.isEmpty)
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

// MARK: - Computed Properties

private extension AppSessionStoreFactoryTests {

    /// 沒有通過的驗證結果
    nonisolated static var rejectedResults: [BiometricAuthService.AuthenticationResult] {
        [.failure, .cancelled]
    }

    /// 匯入前備份不了 SwiftData，可以選擇復原它的阻擋內容
    var backupFailedBlock: LaunchBlock {
        LaunchBlock(
            reason: .switchNotCompleted(.backupFailed),
            legacyStore: .pending(orderCount: nil)
        )
    }
}

// MARK: - Private Method

private extension AppSessionStoreFactoryTests {

    /// 以替身引擎與真正的共用 Store 執行測試，結束時關閉並刪除暫存目錄
    ///
    /// - Parameters:
    ///   - gate: 第一個畫面與引擎一開始的關卡
    ///   - isProtected: 是否啟用 App 鎖定
    ///   - isAuthenticationAvailable: 裝置能不能進行本機驗證，預設可以
    ///   - locale: 系統語言
    ///   - authenticate: 系統驗證的行為，預設成功
    ///   - quarantineStore: 搬移 SwiftData 檔案的方式，預設不做事
    ///   - body: 使用宿主與替身引擎的測試
    /// - Throws: 建立暫存目錄、`body`、關閉共用物件或刪除目錄失敗時丟出錯誤
    func withSession(
        gate: MigrationStatus.LaunchGate,
        isProtected: Bool = false,
        isAuthenticationAvailable: Bool = true,
        locale: Locale = Locale(identifier: "zh-Hant"),
        authenticate: @escaping BiometricAuthService.Authenticate = { _ in .success },
        quarantineStore: @escaping MigrationLaunchPreparer.QuarantineStore = {},
        _ body: (AppSessionStoreFactory.Host, FakeMigrationService) async throws -> Void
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
        let engine = FakeMigrationService(status: MigrationStatus(gate: gate))
        let factory = AppSessionStoreFactory.live(
            environment: environment,
            preparer: MigrationLaunchPreparer(
                migrationService: engine.service,
                initialGate: gate,
                quarantineStore: quarantineStore
            )
        )
        let handle = factory.make()
        try await body(handle.host, engine)
        _ = handle.close()
        try await environment.object.close()
        try directory.remove()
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
        var snapshot = SettingsSnapshot.default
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
                exchangeRates: StubExchangeRateProvider(),
                currencyCatalog: StubCurrencyCatalogProvider(),
                backendAi: StubBackendAiService()
            ),
            aiSummary: IosAiSummaryBindings(
                generator: StubAiSummaryGenerator(),
                userCredentials: SharedSecureCredentialStorage(makeStore: { MockCredentialStore() })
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

    /// 選擇一個處置的意圖
    ///
    /// - Parameter resolution: 選擇的動作
    /// - Returns: 帶著處置代碼的意圖
    func resolutionSelected(_ resolution: LaunchResolution) -> any AppSessionIntent {
        AppSessionIntent.ResolutionSelected(code: resolution.rawValue)
    }
}
