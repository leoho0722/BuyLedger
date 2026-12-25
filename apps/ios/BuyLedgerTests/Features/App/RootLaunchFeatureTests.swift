//
//  RootLaunchFeatureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import BuyLedgerShared
import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootLaunchFeature` 的單元測試，涵蓋主內容出現之前的關卡、幣別快取寫入，以及系統時間與帳本變更的通知
@MainActor
@Suite(
    .dependencies(LedgerChangeClient.keepUnchanged),
    .dependencies(LateWriteFailureClient.reportNoFailures)
)
struct RootLaunchFeatureTests {

    // spectra-scenario: legacy-store-import / The move is interrupted between any two steps
    /// 驗證資料遷移準備好之前主內容不出現，準備好之後才放行
    @Test
    func preparationRequested_準備資料遷移_完成後才放行主內容() async {
        // Given
        let gates = AsyncStream<MigrationStatus.LaunchGate>.makeStream()
        var initial = makeIsolatedLaunchState()
        initial.updateGate(to: .checking)
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.migrationService.prepare = { gates.stream }
        }

        // When
        await store.send(.preparationRequested)
        gates.continuation.yield(.preparing)

        // Then
        await store.receive(\.gateChanged) {
            $0.updateGate(to: .preparing)
        }
        gates.continuation.yield(.ready)
        gates.continuation.finish()
        await store.receive(\.gateChanged) {
            $0.updateGate(to: .ready)
            $0.isObservingLedgerChanges = true
        }
        await store.finish()
    }

    /// 驗證主內容可以出現時訂閱帳本變更，重複回報可出現不再訂閱，離開時取消訂閱
    @Test("重複回報可出現只訂閱一次帳本變更，離開主內容時取消", .timeLimit(.minutes(1)))
    func gateChanged_主內容出現與離開_訂閱一次並在離開時取消() async {
        // Given
        let changes = FakeLedgerChanges()
        var initial = makeIsolatedLaunchState()
        initial.updateGate(to: .checking)
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
        }

        // When
        await store.send(.gateChanged(.ready)) {
            $0.updateGate(to: .ready)
            $0.isObservingLedgerChanges = true
        }
        await store.receive(\.delegate.ledgerChanged, 0)
        await store.send(.gateChanged(.ready))
        changes.advance()

        // Then
        await store.receive(\.delegate.ledgerChanged, 1)
        #expect(changes.subscriptionCount == 1)
        await store.send(.gateChanged(.preparing)) {
            $0.updateGate(to: .preparing)
            $0.isObservingLedgerChanges = false
        }
        await store.finish()
        #expect(changes.cancellationCount == 1)
    }

    /// 驗證主內容可以出現時訂閱寫入失敗次數，離開主內容時取消
    @Test("主內容出現時訂閱寫入失敗次數，離開時取消", .timeLimit(.minutes(1)))
    func gateChanged_主內容出現與離開_訂閱寫入失敗次數並在離開時取消() async {
        // Given
        let cancellationCount = LockIsolated(0)
        var initial = makeIsolatedLaunchState()
        initial.updateGate(to: .checking)
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.lateWriteFailureClient.counts = {
                AsyncStream { continuation in
                    continuation.yield(2)
                    continuation.onTermination = { _ in
                        cancellationCount.withValue {
                            $0 += 1
                        }
                    }
                }
            }
        }

        // When
        await store.send(.gateChanged(.ready)) {
            $0.updateGate(to: .ready)
            $0.isObservingLedgerChanges = true
        }

        // Then
        await store.receive(\.delegate.lateWriteFailuresChanged, 2)
        await store.send(.gateChanged(.preparing)) {
            $0.updateGate(to: .preparing)
            $0.isObservingLedgerChanges = false
        }
        await store.finish()
        #expect(cancellationCount.value == 1)
    }

    // spectra-scenario: shared-presentation-store / A write through the shared module
    // spectra-scenario: shared-presentation-store / An open record is removed through the shared module
    /// 驗證經共用模組寫入後訂單清單含這筆變更，刪除正在看的訂單後詳情關閉
    ///
    /// - Throws: 建立共用資料庫或讀寫失敗時丟出錯誤
    @Test(
        "經共用模組寫入後訂單清單更新，刪除正在看的訂單後詳情關閉",
        .dependencies(TestEnvironment.fixDateEnvironment), .timeLimit(.minutes(1))
    )
    nonisolated func gateChanged_經共用模組寫入_訂單清單與詳情更新() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            try await assertOrderListFollowsSharedWrites(environment)
        }
    }

    /// 驗證阻擋時帶出阻擋畫面，使用者重試期間收起，之後的原因換成新的
    @Test
    func gateChanged_阻擋後重試仍然阻擋_換成新的原因() async {
        // Given
        let missing = LaunchBlock(reason: .sharedUnavailable(.fileMissing), legacyOrderCount: 3)
        let damaged = LaunchBlock(reason: .sharedUnavailable(.damaged), legacyOrderCount: 3)
        var initial = makeIsolatedLaunchState()
        initial.updateGate(to: .checking)
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        }

        // When
        await store.send(.gateChanged(.blocked(missing))) {
            $0.updateGate(to: .blocked(missing))
            $0.block = LaunchBlockFeature.State(block: missing)
        }
        await store.send(.gateChanged(.preparing)) {
            $0.updateGate(to: .preparing)
            $0.block = nil
        }

        // Then
        await store.send(.gateChanged(.blocked(damaged))) {
            $0.updateGate(to: .blocked(damaged))
            $0.block = LaunchBlockFeature.State(block: damaged)
        }
    }

    /// 驗證重試直接交給遷移引擎，不必解鎖
    @Test
    func resolutionRequested_重試_直接交給引擎() async {
        // Given
        let reason = LaunchBlockReason.sharedUnavailable(.fileMissing)
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = makeBlockedStore(reason: reason, recording: requests)

        // When
        await store.send(
            .block(.presented(.delegate(.resolutionRequested(.retry, reason: reason))))
        )

        // Then
        await store.finish()
        #expect(requests.value == [.resolveBlock(.retry, reason: reason)])
    }

    /// 驗證復原 SwiftData 交給根功能的畫面處理，不交給遷移引擎，也不必解鎖
    @Test
    func resolutionRequested_復原SwiftData_交給根功能() async {
        // Given
        let reason = LaunchBlockReason.sharedUnavailable(.fileMissing)
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = makeBlockedStore(reason: reason, recording: requests)

        // When
        await store.send(
            .block(.presented(.delegate(.resolutionRequested(.recoverLegacyStore, reason: reason))))
        )

        // Then
        await store.receive(\.delegate.legacyStoreRecoveryRequested)
        await store.finish()
        #expect(requests.value.isEmpty)
    }

    // spectra-scenario: app-lock / A blocking screen while protection is on
    /// 驗證會改變主要來源的動作要等解鎖的結果，成功才交給遷移引擎，沒有成功就放棄
    ///
    /// - Parameters:
    ///   - resolution: 使用者選擇的動作
    ///   - isUnlocked: 是否已經解鎖
    @Test(
        arguments: [.continueWithLegacyStore, .restoreFromSharedStore, .continueEmpty]
            as [LaunchResolution],
        [true, false]
    )
    func unlockFinished_改變主要來源的動作_解鎖後才交給引擎(
        resolution: LaunchResolution,
        isUnlocked: Bool
    ) async {
        // Given
        let reason = LaunchBlockReason.legacyStoreEmpty(canRestore: true)
        let request = MigrationRequest.resolveBlock(resolution, reason: reason)
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = makeBlockedStore(reason: reason, recording: requests)
        await store.send(
            .block(.presented(.delegate(.resolutionRequested(resolution, reason: reason))))
        ) {
            $0.requestAwaitingUnlock = request
        }
        await store.receive(\.delegate.unlockRequired)
        #expect(requests.value.isEmpty)

        // When
        await store.send(.unlockFinished(isUnlocked: isUnlocked)) {
            $0.requestAwaitingUnlock = nil
            $0.block?.hasFailedUnlock = !isUnlocked
        }

        // Then
        await store.finish()
        #expect(requests.value == (isUnlocked ? [request] : []))
    }

    /// 驗證阻擋畫面的狀態頁要等解鎖的結果，成功才打開，沒有成功就說明，兩者都不要求遷移引擎做事
    ///
    /// - Parameter isUnlocked: 是否已經解鎖
    @Test("阻擋畫面的遷移狀態頁解鎖後才打開", arguments: [true, false])
    func unlockFinished_打開狀態頁_解鎖後才打開(isUnlocked: Bool) async {
        // Given
        let reason = LaunchBlockReason.switchAborted(.switchAborted)
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = makeBlockedStore(reason: reason, recording: requests)
        await store.send(.block(.presented(.view(.migrationStatusButtonTapped))))
        await store.receive(\.block.presented.delegate.migrationStatusUnlockRequested) {
            $0.requestAwaitingUnlock = .refreshReport
        }
        await store.receive(\.delegate.unlockRequired)

        // When
        await store.send(.unlockFinished(isUnlocked: isUnlocked)) {
            $0.requestAwaitingUnlock = nil
            $0.block?.hasFailedUnlock = !isUnlocked
        }

        // Then
        if isUnlocked {
            await store.receive(\.block.presented.migrationStatusUnlocked) {
                $0.block?.destination = .migrationStatus(
                    MigrationStatusFeature.State(
                        mode: .needsAttention(.switchAborted),
                        blockReason: reason
                    )
                )
            }
        }
        await store.finish()
        #expect(requests.value.isEmpty)
    }

    // spectra-scenario: shadow-dual-write / The app is closed after every use
    /// 驗證主內容出現後先要求匯入，再要求每日比對
    @Test
    func loadRequested_主內容出現後_要求匯入再比對() async {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        let store = TestStore(initialState: makeIsolatedLaunchState()) {
            RootLaunchFeature()
        } withDependencies: {
            $0.currencyMetadataService.refreshIfStale = { _ in
                false
            }
            $0.currencyMetadataService.fetchCodes = {
                []
            }
            $0.migrationService.send = { request in
                requests.withValue {
                    $0.append(request)
                }
            }
            $0.significantTimeChangeService.changes = {
                AsyncStream {
                    $0.finish()
                }
            }
        }

        // When
        await store.send(.loadRequested)

        // Then
        await store.receive(\.currencyCodesResponse.success, [])
        await store.finish()
        #expect(requests.value == [.importLegacyStore, .compareStoresDaily])
    }

    // spectra-scenario: shadow-dual-write / The app stays open past midnight
    /// 驗證主內容出現之後才在回到前景時要求每日比對；之前由載入要求
    ///
    /// - Parameters:
    ///   - gate: 主內容能不能出現
    ///   - expected: 預期送出的工作
    @Test(
        arguments: [
            (.checking, []),
            (.preparing, []),
            (.blocked(LaunchBlock(reason: .stateFileUnavailable)), []),
            (.ready, [.compareStoresDaily]),
        ] as [(MigrationStatus.LaunchGate, [MigrationRequest])]
    )
    func dailyComparisonRequested_依主內容是否出現_決定要不要比對(
        gate: MigrationStatus.LaunchGate,
        expected: [MigrationRequest]
    ) async {
        // Given
        let requests = LockIsolated<[MigrationRequest]>([])
        var initial = makeIsolatedLaunchState()
        initial.updateGate(to: gate)
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.migrationService.send = { request in
                requests.withValue {
                    $0.append(request)
                }
            }
        }

        // When
        await store.send(.dailyComparisonRequested)

        // Then
        await store.finish()
        #expect(requests.value == expected)
    }

    /// 驗證啟動載入時以七天期限刷新幣別，接著讀取快取並回報結果，刷新在讀取之前進行
    @Test
    func loadRequested_啟動載入_以七天期限刷新後讀取快取() async {
        // Given
        let refreshTTLs = LockIsolated<[TimeInterval]>([])
        let calls = LockIsolated<[String]>([])
        let initial = makeIsolatedLaunchState()
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.currencyMetadataService.refreshIfStale = { ttl in
                refreshTTLs.withValue {
                    $0.append(ttl)
                }
                calls.withValue {
                    $0.append("refresh")
                }
                return false
            }
            $0.currencyMetadataService.fetchCodes = {
                calls.withValue {
                    $0.append("fetch")
                }
                return []
            }
            $0.migrationService.send = { _ in }
            $0.significantTimeChangeService.changes = {
                AsyncStream {
                    $0.finish()
                }
            }
        }

        // When
        await store.send(.loadRequested)

        // Then
        await store.receive(\.currencyCodesResponse.success, [])
        await store.finish()
        #expect(refreshTTLs.value == [604_800])
        #expect(calls.value == ["refresh", "fetch"])
    }

    /// 驗證收到系統的重大時間變更時，送出時間變更通知，之後才回報幣別讀取結果
    @Test
    func loadRequested_收到重大時間變更_送出時間變更委派() async {
        // Given
        let timeChanges = AsyncStream<Void>.makeStream()
        let currencyRelease = AsyncStream<Void>.makeStream()
        let initial = makeIsolatedLaunchState()
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.currencyMetadataService.refreshIfStale = { _ in
                var iterator = currencyRelease.stream.makeAsyncIterator()
                _ = await iterator.next()
                return false
            }
            $0.currencyMetadataService.fetchCodes = {
                []
            }
            $0.migrationService.send = { _ in }
            $0.significantTimeChangeService.changes = {
                timeChanges.stream
            }
        }

        // When
        await store.send(.loadRequested)

        // Then
        timeChanges.continuation.yield(())
        timeChanges.continuation.finish()
        await store.receive(\.delegate.significantTimeChanged)
        currencyRelease.continuation.finish()
        await store.receive(\.currencyCodesResponse.success, [])
        await store.finish()
    }

    /// 驗證連續請求載入時取代前一次時間監聽，系統廣播一次變更只送出一次委派
    @Test(.dependencies(TestEnvironment.fixDateEnvironment), .timeLimit(.minutes(1)))
    func loadRequested_連續送出兩次_只保留最後一次時間監聽() async {
        // Given
        let subscriptions = LockIsolated<[AsyncStream<Void>.Continuation]>([])
        let hasTerminated = LockIsolated<[Bool]>([])
        let subscriptionStarted = AsyncStream<Int>.makeStream()
        var subscriptionIterator = subscriptionStarted.stream.makeAsyncIterator()
        let initial = makeIsolatedLaunchState()
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.currencyMetadataService.refreshIfStale = { _ in
                false
            }
            $0.currencyMetadataService.fetchCodes = {
                []
            }
            $0.migrationService.send = { _ in }
            $0.significantTimeChangeService.changes = {
                let timeChanges = AsyncStream<Void>.makeStream()
                let subscriptionIndex = subscriptions.withValue {
                    let index = $0.count
                    $0.append(timeChanges.continuation)
                    return index
                }
                hasTerminated.withValue {
                    $0.append(false)
                }
                timeChanges.continuation.onTermination = { _ in
                    hasTerminated.withValue {
                        $0[subscriptionIndex] = true
                    }
                }
                subscriptionStarted.continuation.yield(subscriptionIndex)
                return timeChanges.stream
            }
        }
        await store.send(.loadRequested)
        await store.receive(\.currencyCodesResponse.success, [])
        let firstSubscription = await subscriptionIterator.next()
        #expect(firstSubscription == 0)

        // When
        await store.send(.loadRequested)

        // Then
        await store.receive(\.currencyCodesResponse.success, [])
        let secondSubscription = await subscriptionIterator.next()
        #expect(secondSubscription == 1)
        #expect(subscriptions.value.count == 2)
        #expect(hasTerminated.value == [true, false])
        for continuation in subscriptions.value {
            continuation.yield(())
        }
        await store.receive(\.delegate.significantTimeChanged)
        for continuation in subscriptions.value {
            continuation.finish()
        }
        subscriptionStarted.continuation.finish()
        await store.finish()
        #expect(hasTerminated.value == [true, true])
    }

    /// 驗證快取回傳非空清單時，共用幣別清單改為快取內容
    @Test
    func currencyCodesResponse_成功且非空_寫入共用幣別清單() async {
        // Given
        let initial = makeIsolatedLaunchState()
        initial.$currencyCodes.withLock {
            $0 = [.usd]
        }
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        }

        // When
        await store.send(
            .currencyCodesResponse(.success([.twd, .jpy, CurrencyCode(rawValue: "EUR")]))
        ) {
            $0.$currencyCodes.withLock {
                $0 = [.twd, .jpy, CurrencyCode(rawValue: "EUR")]
            }
        }

        // Then
        #expect(store.state.currencyCodes == [.twd, .jpy, CurrencyCode(rawValue: "EUR")])
    }

    /// 驗證快取回傳空清單時，保留原有的非空共用清單
    @Test
    func currencyCodesResponse_成功但為空_保留原共用清單() async {
        // Given
        let initial = makeIsolatedLaunchState()
        initial.$currencyCodes.withLock {
            $0 = [.usd]
        }
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        }

        // When
        await store.send(.currencyCodesResponse(.success([])))

        // Then
        #expect(store.state.currencyCodes == [.usd])
    }

    /// 驗證快取讀取失敗時，保留原有的非空共用清單
    @Test
    func currencyCodesResponse_讀取失敗_保留原共用清單() async {
        // Given
        let initial = makeIsolatedLaunchState()
        initial.$currencyCodes.withLock {
            $0 = [.usd]
        }
        let store = TestStore(initialState: initial) {
            RootLaunchFeature()
        }

        // When
        await store.send(.currencyCodesResponse(.failure(.api(.http(statusCode: 503)))))

        // Then
        #expect(store.state.currencyCodes == [.usd])
    }
}

// MARK: - Private Method

private extension RootLaunchFeatureTests {

    /// 建立使用獨立記憶體儲存的啟動狀態，避免改寫幣別清單影響同批次的其他測試
    ///
    /// - Returns: 幣別清單為空的啟動狀態
    func makeIsolatedLaunchState() -> RootLaunchFeature.State {
        withDependencies {
            $0.defaultInMemoryStorage = InMemoryStorage()
        } operation: {
            RootLaunchFeature.State()
        }
    }

    /// 讓根功能接收正式的變更通知，確認共用模組的寫入反映到訂單清單與詳情
    ///
    /// - Parameter environment: 資料庫是空的共用物件
    /// - Throws: 讀寫共用資料庫失敗時丟出錯誤
    func assertOrderListFollowsSharedWrites(
        _ environment: KotlinReference<SharedEnvironment>
    ) async throws {
        // Given
        let service = SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
        let changes = withDependencies {
            $0.sharedEnvironment = environment
        } operation: {
            LedgerChangeClient.liveValue
        }
        // 放行之後才讀取，讀取結果一定排在通知分派的事件之後
        let gate = LockIsolated(WriteGate())
        let dashboardFactory = MockDashboardStoreFactory()
        let insightsFactory = MockInsightsStoreFactory()
        let initial = RootFeatureTestSupport.makeIsolatedRootState {
            RootFeature.State(launchGate: .checking)
        }
        initial.orders.load.$hasLoaded.withLock {
            $0 = true
        }
        let campaignFactory = MockCampaignStoreFactory()
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.dashboardStoreFactory = dashboardFactory.factory
            $0.campaignStoreFactory = campaignFactory.factory
            $0.insightsStoreFactory = insightsFactory.factory
            $0.ledgerChangeClient = changes
            $0.orderService.fetchOrders = { () throws(PersistenceError) in
                await gate.value.wait()
                return try await service.fetchOrders()
            }
        }
        await store.send(.launch(.gateChanged(.ready))) {
            let dashboardHandle = try #require(dashboardFactory.handles.first)
            let campaignsHandle = try #require(campaignFactory.handles.first)
            let insightsHandle = try #require(insightsFactory.handles.first)
            $0.launch.updateGate(to: .ready)
            $0.launch.isObservingLedgerChanges = true
            $0.dashboard = RootFeature.DashboardElement.State(handle: dashboardHandle)
            $0.campaigns.list = CampaignFeature.ListElement.State(handle: campaignsHandle)
            $0.insights = RootFeature.InsightsElement.State(handle: insightsHandle)
        }
        await receiveLedgerChange(in: store, changes: changes)
        gate.value.open()
        await store.receive(\.orders.load.loadResponse, timeout: .seconds(5))
        await store.receive(\.orders.load.delegate.contentApplied)

        // When
        gate.setValue(WriteGate())
        try await service.createOrder(OrderServiceTestSupport.makeOrder(id: "A1"))
        let created = try await service.fetchOrders()
        await receiveLedgerChange(in: store, changes: changes)
        gate.value.open()

        // Then
        await store.receive(\.orders.load.loadResponse, timeout: .seconds(5)) {
            $0.orders.$orders.withLock {
                $0 = created
            }
        }
        await store.receive(\.orders.load.delegate.contentApplied)
        #expect(created.map(\.id) == ["A1"])

        // When
        await store.send(.orders(.view(.detailSelectionChanged("A1")))) {
            $0.orders.detail.showDetail(orderID: "A1")
        }
        gate.setValue(WriteGate())
        try await service.removeOrder("A1")
        await receiveLedgerChange(in: store, changes: changes)
        gate.value.open()

        // Then
        await store.receive(\.orders.load.loadResponse, timeout: .seconds(5)) {
            $0.orders.$orders.withLock {
                $0 = []
            }
        }
        await store.receive(\.orders.load.delegate.contentApplied) {
            $0.orders.detail.path = StackState()
        }
        await store.send(.launch(.gateChanged(.preparing))) {
            $0.launch.updateGate(to: .preparing)
            $0.launch.isObservingLedgerChanges = false
            $0.dashboard = nil
            $0.campaigns.list = nil
            $0.insights = nil
        }
        await store.finish()
    }

    /// 依序接收一次帳本變更分派給三個載入功能的事件；只有載入過的訂單開始重新讀取
    ///
    /// - Parameters:
    ///   - store: 帳本剛改變或剛開始訂閱的測試 `store`
    ///   - changes: 讀取變更序號的依賴
    func receiveLedgerChange(
        in store: TestStoreOf<RootFeature>,
        changes: LedgerChangeClient
    ) async {
        await store.receive(\.launch.delegate.ledgerChanged, timeout: .seconds(5))
        await store.receive(\.orders.rootRequest.refresh)
        await store.receive(\.campaignLoad.refreshRequested)
        await store.receive(\.more.catalogRefreshRequested)
        await store.receive(\.orders.load.refreshRequested) {
            $0.orders.load.refreshGate.beginRead(sequence: changes.currentSequence())
        }
        await store.receive(\.more.catalog.refreshRequested)
    }

    /// 建立停在阻擋畫面的 `TestStore`
    ///
    /// - Parameters:
    ///   - reason: 阻擋的原因
    ///   - requests: 記下交給遷移引擎的工作
    /// - Returns: 停在阻擋畫面的 `TestStore`
    func makeBlockedStore(
        reason: LaunchBlockReason,
        recording requests: LockIsolated<[MigrationRequest]>
    ) -> TestStoreOf<RootLaunchFeature> {
        var initial = makeIsolatedLaunchState()
        initial.updateGate(to: .blocked(LaunchBlock(reason: reason)))
        return TestStore(initialState: initial) {
            RootLaunchFeature()
        } withDependencies: {
            $0.migrationService.send = { request in
                requests.withValue {
                    $0.append(request)
                }
            }
        }
    }
}
