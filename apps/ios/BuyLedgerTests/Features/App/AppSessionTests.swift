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

/// `AppSession` 的單元測試，涵蓋啟動後執行一次的工作、回到前景的通知與資料遷移狀態頁的模型
///
/// - Note: 等待的事一直沒有發生時不會停止等待，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct AppSessionTests {

    // MARK: - Properties

    /// 觀察內容改變的等待方式
    private let observationSupport = ObservationTestSupport()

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

    /// 驗證主內容可以出現之後才要求匯入的收尾，不受鎖定影響
    @Test("主內容可以出現之後要求匯入的收尾")
    func viewState_主內容可以出現_要求匯入的收尾() async {
        // Given
        let storeFactory = MockAppSessionStoreFactory(viewState: makeViewState(phase: .checking))
        let engine = MockMigrationService()
        let session = makeSession(storeFactory, engine: engine)

        // When
        storeFactory.update { $0.phase = .preparing }
        await observationSupport.wait { session.viewState.phase == .preparing }
        let requestsBeforeReady = engine.requests
        storeFactory.update {
            $0.phase = .ready
            $0.showsLockScreen = true
        }
        await waitForStartupRequests(engine)

        // Then
        #expect(requestsBeforeReady.isEmpty)
        #expect(engine.requests == [.cleanUpAfterLaunch])
        #expect(session.viewState.showsLockScreen)
    }

    /// 驗證鎖定與解鎖讓狀態改變時，不會再要求一次啟動的工作
    @Test("啟動的工作每次啟動只要求一次")
    func viewState_主內容出現後狀態再改變_不重複要求() async {
        // Given
        let storeFactory = MockAppSessionStoreFactory()
        let engine = MockMigrationService()
        let session = makeSession(storeFactory, engine: engine)
        await waitForStartupRequests(engine)

        // When
        storeFactory.update { $0.showsLockScreen = true }
        await observationSupport.wait { session.viewState.showsLockScreen }
        storeFactory.update { $0.showsLockScreen = false }
        await observationSupport.wait { !session.viewState.showsLockScreen }

        // Then
        #expect(engine.requests == [.cleanUpAfterLaunch])
    }

    /// 驗證三種階段都先交給 Store，只有回到前景才接著通知共用模組，遷移不會多出工作
    ///
    /// - Parameter scenePhase: 新的場景階段
    @Test("回到前景才通知共用模組，不要求遷移工作", arguments: AppScenePhase.allCases)
    func changeScenePhase_每一種階段_回到前景才通知共用模組(scenePhase: AppScenePhase) async {
        // Given
        let storeFactory = MockAppSessionStoreFactory()
        let engine = MockMigrationService()
        let events = EventLog()
        let session = makeSession(
            storeFactory,
            engine: engine,
            notifyForeground: { events.append("回到前景：意圖 \(storeFactory.intents.count)") }
        )
        await waitForStartupRequests(engine)

        // When
        session.changeScenePhase(to: scenePhase)

        // Then
        #expect(engine.requests == [.cleanUpAfterLaunch])
        #expect(events.events == (scenePhase == .active ? ["回到前景：意圖 2"] : []))
        #expect(
            storeFactory.intents == [.scenePhaseChanged(.inactive), .scenePhaseChanged(scenePhase)]
        )
    }

    /// 驗證主內容還不能出現時，回到前景仍交給 Store 並通知共用模組，不要求遷移工作
    ///
    /// - Parameter phase: 啟動的階段
    @Test(
        "主內容還不能出現時，回到前景仍通知共用模組",
        arguments: [
            .checking,
            .preparing,
            .blocked(LaunchBlockViewState(block: LaunchBlock(reason: .stateFileUnwritable))),
            .legacyStoreUnavailable(PersistenceFailureViewState()),
        ] as [AppSessionViewState.Phase]
    )
    func changeScenePhase_主內容不能出現_仍通知共用模組(phase: AppSessionViewState.Phase) {
        // Given
        let storeFactory = MockAppSessionStoreFactory(viewState: makeViewState(phase: phase))
        let engine = MockMigrationService()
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

    /// 驗證從阻擋畫面打開的狀態頁一開始就有同一個原因，重新檢查使用同一組遷移操作
    @Test("狀態頁的模型帶著阻擋原因，使用同一組操作")
    func makeMigrationStatusModel_由阻擋畫面打開_帶著原因與相同的操作() {
        // Given
        let reason = LaunchBlockReason.switchNotCompleted(.backupFailed)
        let block = LaunchBlock(reason: reason)
        let engine = MockMigrationService(status: MigrationStatus(gate: .blocked(block)))
        let blocked = LaunchBlockViewState(block: block, isMigrationStatusPresented: true)
        let storeFactory = MockAppSessionStoreFactory(
            viewState: makeViewState(phase: .blocked(blocked))
        )
        let session = makeSession(storeFactory, engine: engine)

        // When
        let model = session.makeMigrationStatusModel(blockReason: reason)
        let initialReason = model.viewState.blockReason
        model.recheck()

        // Then
        #expect(initialReason == reason)
        #expect(engine.requests == [.resolveBlock(.retry, reason: reason)])
        #expect(session.makeMigrationStatusModel().viewState.blockReason == nil)
    }
}

// MARK: - Nested Types

private extension AppSessionTests {

    /// 共用 Store 收到的意圖
    typealias AppSessionIntent = SharedPresentation.session.AppSessionIntent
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
    /// - Returns: 已經建立 Store 的 `AppSession`
    func makeSession(
        _ storeFactory: MockAppSessionStoreFactory,
        engine: MockMigrationService = MockMigrationService(),
        scenePhase: AppScenePhase = .inactive,
        notifyForeground: @escaping () -> Void = {}
    ) -> AppSession {
        AppSession(
            storeFactory: storeFactory.factory,
            scenePhase: scenePhase,
            migrationService: engine.service,
            notifyForeground: notifyForeground
        )
    }

    /// 等到啟動時的收尾已經要求
    ///
    /// - Parameter engine: 記下工作的替身引擎
    func waitForStartupRequests(_ engine: MockMigrationService) async {
        var arrivals = engine.arrivals.makeAsyncIterator()
        while engine.requests.isEmpty, await arrivals.next() != nil {}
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
