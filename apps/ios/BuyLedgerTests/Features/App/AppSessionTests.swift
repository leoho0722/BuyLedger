//
//  AppSessionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `AppSession` 的單元測試，涵蓋啟動後執行一次的工作、每日比對的時機與資料遷移狀態頁的模型
///
/// - Note: 等待的事一直沒有發生時不會停止等待，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct AppSessionTests {

    /// 驗證建立時只建立一個 Store，並立刻送出目前的場景階段
    ///
    /// - Parameter scenePhase: 建立時的場景階段
    @Test("建立時只建立一個 Store，並送出目前的場景階段", arguments: AppScenePhase.allCases)
    func init_建立_建立一個Store並送出場景階段(scenePhase: AppScenePhase) {
        // Given
        let storeFactory = MockAppSessionStoreFactory(viewState: makeViewState(phase: .checking))

        // When
        let session = makeSession(storeFactory, scenePhase: scenePhase)

        // Then
        #expect(session.viewState.phase == .checking)
        #expect(storeFactory.handles.count == 1)
        #expect(storeFactory.intents == [.scenePhaseChanged(scenePhase)])
        #expect(storeFactory.closeCount == 0)
    }

    // spectra-scenario: shadow-dual-write / The app is closed after every use
    /// 驗證主內容可以出現之後才先要求匯入再要求每日比對，接著以七天期限更新幣別，不受鎖定影響
    @Test("主內容可以出現之後依序要求匯入、比對與更新幣別")
    func viewState_主內容可以出現_依序要求啟動工作() async {
        // Given
        let storeFactory = MockAppSessionStoreFactory(viewState: makeViewState(phase: .checking))
        let engine = FakeMigrationService()
        let events = EventLog()
        let refreshed = Signal()
        let session = makeSession(
            storeFactory,
            engine: engine,
            refreshCurrencies: { ttl in
                events.append("更新幣別 \(Int(ttl))")
                refreshed.send()
            }
        )

        // When
        storeFactory.update { $0.phase = .preparing }
        await ObservationTestSupport.wait { session.viewState.phase == .preparing }
        let requestsBeforeReady = engine.requests
        let eventsBeforeReady = events.events
        storeFactory.update {
            $0.phase = .ready
            $0.showsLockScreen = true
        }
        await refreshed.wait()

        // Then
        #expect(requestsBeforeReady.isEmpty)
        #expect(eventsBeforeReady.isEmpty)
        #expect(engine.requests == [.importLegacyStore, .compareStoresDaily])
        #expect(events.events == ["更新幣別 604800"])
        #expect(session.viewState.showsLockScreen)
    }

    /// 驗證鎖定與解鎖讓狀態改變時，不會再要求一次啟動的工作
    @Test("啟動的工作每次啟動只要求一次")
    func viewState_主內容出現後狀態再改變_不重複要求() async {
        // Given
        let storeFactory = MockAppSessionStoreFactory()
        let engine = FakeMigrationService()
        let events = EventLog()
        let refreshed = Signal()
        let session = makeSession(
            storeFactory,
            engine: engine,
            refreshCurrencies: { _ in
                events.append("更新幣別")
                refreshed.send()
            }
        )
        await refreshed.wait()

        // When
        storeFactory.update { $0.showsLockScreen = true }
        await ObservationTestSupport.wait { session.viewState.showsLockScreen }
        storeFactory.update { $0.showsLockScreen = false }
        await ObservationTestSupport.wait { !session.viewState.showsLockScreen }

        // Then
        #expect(engine.requests == [.importLegacyStore, .compareStoresDaily])
        #expect(events.events == ["更新幣別"])
    }

    /// 驗證更新幣別失敗時主內容仍然可以使用，匯入與比對照常要求
    @Test("更新幣別失敗不影響主內容")
    func viewState_更新幣別失敗_主內容不受影響() async {
        // Given
        let storeFactory = MockAppSessionStoreFactory()
        let engine = FakeMigrationService()
        let refreshed = Signal()

        // When
        let session = makeSession(
            storeFactory,
            engine: engine,
            refreshCurrencies: { _ throws(CurrencyMetadataServiceError) in
                refreshed.send()
                throw .persistence(.emptyCodeList)
            }
        )
        await refreshed.wait()

        // Then
        #expect(session.viewState == .sample)
        #expect(engine.requests == [.importLegacyStore, .compareStoresDaily])
    }

    // spectra-scenario: shadow-dual-write / The app stays open past midnight
    /// 驗證主內容可以出現時，三種階段都先交給 Store，只有回到前景才接著通知共用模組，最後要求每日比對
    ///
    /// - Parameter scenePhase: 新的場景階段
    @Test("主內容可以出現時，回到前景才要求每日比對", arguments: AppScenePhase.allCases)
    func changeScenePhase_主內容可以出現_回到前景才要求比對(scenePhase: AppScenePhase) async {
        // Given
        let storeFactory = MockAppSessionStoreFactory()
        let engine = FakeMigrationService()
        let events = EventLog()
        let refreshed = Signal()
        let session = makeSession(
            storeFactory,
            engine: engine,
            notifyForeground: {
                let intentCount = storeFactory.intents.count
                events.append("回到前景：意圖 \(intentCount)、遷移工作 \(engine.requests.count)")
            },
            refreshCurrencies: { _ in refreshed.send() }
        )
        await refreshed.wait()
        let startupCount = engine.requests.count

        // When
        session.changeScenePhase(to: scenePhase)

        // Then
        let expected: [MigrationRequest] = scenePhase == .active ? [.compareStoresDaily] : []
        #expect(Array(engine.requests.dropFirst(startupCount)) == expected)
        #expect(
            events.events == (
                scenePhase == .active ? ["回到前景：意圖 2、遷移工作 \(startupCount)"] : []
            )
        )
        #expect(
            storeFactory.intents == [.scenePhaseChanged(.inactive), .scenePhaseChanged(scenePhase)]
        )
    }

    /// 驗證主內容還不能出現時，回到前景仍交給 Store 並通知共用模組，不要求比對
    ///
    /// - Parameter phase: 啟動的階段
    @Test(
        "主內容還不能出現時，回到前景不要求比對",
        arguments: [
            .checking,
            .preparing,
            .blocked(LaunchBlockViewState(block: LaunchBlock(reason: .stateFileUnavailable))),
            .storeUnavailable(PersistenceFailureViewState()),
        ] as [AppSessionViewState.Phase]
    )
    func changeScenePhase_主內容不能出現_不要求比對(phase: AppSessionViewState.Phase) {
        // Given
        let storeFactory = MockAppSessionStoreFactory(viewState: makeViewState(phase: phase))
        let engine = FakeMigrationService()
        let events = EventLog()
        let session = makeSession(
            storeFactory,
            engine: engine,
            notifyForeground: { events.append("回到前景") }
        )

        // When
        session.changeScenePhase(to: .active)

        // Then
        #expect(engine.requests.isEmpty)
        #expect(events.events == ["回到前景"])
        #expect(storeFactory.intents.last == .scenePhaseChanged(.active))
    }

    /// 驗證畫面送出的意圖原樣交給 Store
    @Test("畫面送出的意圖原樣交給 Store")
    func send_畫面的意圖_原樣交給Store() {
        // Given
        let storeFactory = MockAppSessionStoreFactory(viewState: makeViewState(phase: .checking))
        let session = makeSession(storeFactory)

        // When
        session.send(AppSessionIntent.ResolutionSelected(code: "retry"))
        session.send(AppSessionIntent.LateFailureNoticeDismissed(shownCount: 3))

        // Then
        #expect(
            storeFactory.intents == [
                .scenePhaseChanged(.inactive),
                .resolutionSelected(code: "retry"),
                .lateFailureNoticeDismissed(shownCount: 3),
            ]
        )
    }

    /// 驗證從阻擋畫面打開的狀態頁一開始就有同一個原因，重新檢查使用同一組遷移操作，天數以傳入的時間計算
    @Test("狀態頁的模型帶著阻擋原因，使用同一組操作與時間")
    func makeMigrationStatusModel_由阻擋畫面打開_帶著原因與相同的操作() async {
        // Given
        let reason = LaunchBlockReason.switchAborted(.backupFailed)
        let block = LaunchBlock(reason: reason)
        let engine = FakeMigrationService(status: MigrationStatus(gate: .blocked(block)))
        let blocked = LaunchBlockViewState(block: block, isMigrationStatusPresented: true)
        let storeFactory = MockAppSessionStoreFactory(
            viewState: makeViewState(phase: .blocked(blocked))
        )
        let session = makeSession(storeFactory, engine: engine)

        // When
        let model = session.makeMigrationStatusModel(blockReason: reason)
        let initialReason = model.viewState.blockReason
        model.recheck()
        let requestsAfterRecheck = engine.requests
        let observation = Task { await model.observe() }
        await ObservationTestSupport.wait { model.viewState.receivedAt != nil }
        observation.cancel()
        await observation.value

        // Then
        #expect(initialReason == reason)
        #expect(requestsAfterRecheck == [.resolveBlock(.retry, reason: reason)])
        #expect(model.viewState.receivedAt == TestEnvironment.fixedNow)
        #expect(session.makeMigrationStatusModel().viewState.blockReason == nil)
    }
}

// MARK: - Nested Types

private extension AppSessionTests {

    /// 共用 Store 收到的意圖
    typealias AppSessionIntent = SharedPresentation.session.AppSessionIntent

    /// 更新幣別清單時執行的動作
    ///
    /// - Parameter ttl: 快取的期限
    typealias RefreshCurrencies = @Sendable (
        _ ttl: TimeInterval
    ) async throws(CurrencyMetadataServiceError) -> Void
}

// MARK: - Private Method

private extension AppSessionTests {

    /// 建立使用替身的 `AppSession`
    ///
    /// - Parameters:
    ///   - storeFactory: 提供畫面內容並記下意圖的替身
    ///   - engine: 記下工作的替身引擎
    ///   - scenePhase: 建立時的場景階段
    ///   - notifyForeground: 通知共用模組回到前景時執行的動作，預設不做事
    ///   - refreshCurrencies: 更新幣別清單時執行的動作，預設不做事
    /// - Returns: 已經建立 Store 的 `AppSession`
    func makeSession(
        _ storeFactory: MockAppSessionStoreFactory,
        engine: FakeMigrationService = FakeMigrationService(),
        scenePhase: AppScenePhase = .inactive,
        notifyForeground: @escaping () -> Void = {},
        refreshCurrencies: @escaping RefreshCurrencies = { _ in }
    ) -> AppSession {
        AppSession(
            storeFactory: storeFactory.factory,
            scenePhase: scenePhase,
            migrationService: engine.service,
            currencyMetadataService: CurrencyMetadataService(
                fetchCodes: { [] },
                refreshIfStale: { ttl throws(CurrencyMetadataServiceError) in
                    try await refreshCurrencies(ttl)
                    return true
                }
            ),
            notifyForeground: notifyForeground,
            now: { TestEnvironment.fixedNow }
        )
    }

    /// 建立指定啟動階段的畫面內容，沒有鎖定
    ///
    /// - Parameter phase: 啟動的階段
    /// - Returns: 只改了階段的範例內容
    func makeViewState(phase: AppSessionViewState.Phase) -> AppSessionViewState {
        var viewState = AppSessionViewState.sample
        viewState.phase = phase
        return viewState
    }
}
