//
//  RootFeatureForegroundTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `RootFeature` 的單元測試，以 `TestStore` 驗證回到前景、跨午夜與系統時間變更時，App 鎖定的辨識類型與訂單的日期脈絡同步更新
@MainActor
@Suite(
    .dependencies(TestEnvironment.fixDateEnvironment),
    .dependencies(LedgerChangeClient.keepUnchanged)
)
struct RootFeatureForegroundTests {

    // MARK: - Properties

    /// 跨入下月的時間 (2026-05-01 00:00 UTC)
    private static let mayFirst = Date(timeIntervalSince1970: 1_777_593_600)

    /// 驗證回到前景時，App 鎖定的生物辨識類型更新為裝置回報的類型，已開啟的設定頁沿用同一個共用 Store
    @Test
    func appLock_回到前景_辨識類型同步而且設定頁不重建() async {
        // Given
        let factory = MockSettingsStoreFactory()
        // 只差週起點的舊行事曆，刷新後應換回注入的行事曆
        var staleCalendar = TestEnvironment.fixedCalendar()
        staleCalendar.firstWeekday = 2
        var initial = RootFeature.State(appVersion: "1.7.0 (312)")
        initial.more.path.append(factory.makeElement())
        initial.orders.list.dateContext = OrderDateContext(
            now: Date(timeIntervalSince1970: 1_777_420_800), // 2026-04-29 00:00 UTC
            calendar: staleCalendar
        )
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.biometricAuthService.biometryType = {
                .faceID
            }
            $0.migrationService.send = { _ in }
        }

        // When
        await store.send(.appLock(.view(.scenePhaseChanged(.active)))) {
            $0.appLock.biometryType = .faceID
        }

        // Then
        await store.receive(\.appLock.delegate.didBecomeActive) {
            $0.orders.list.dateContext = OrderDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
        }
        await store.receive(\.launch.dailyComparisonRequested)
        await RootFeatureTestSupport.receiveLedgerRefreshRequests(in: store)
        await store.finish()
        #expect(store.state.appLock.biometryType == .faceID)
        #expect(store.state.more.path == initial.more.path)
        #expect(factory.closeCounts == [0])
        #expect(store.state.preferences == initial.preferences)
    }

    /// 驗證跨午夜回到前景時，訂單的日期脈絡改為新的一天與目前的行事曆
    @Test
    func appLock_跨午夜後回到前景_訂單日期脈絡改為新的一天() async {
        // Given
        var calendar = TestEnvironment.fixedCalendar()
        calendar.firstWeekday = 2
        let nextDay = Date(timeIntervalSince1970: 1_778_632_200) // 2026-05-13 00:30 UTC
        let initial = makeRecordedDateState(
            recordedDate: Date(timeIntervalSince1970: 1_778_580_000), // 2026-05-12 10:00 UTC
            calendar: TestEnvironment.fixedCalendar()
        )
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(nextDay)
            $0.calendar = calendar
            $0.biometricAuthService.biometryType = {
                .unavailable
            }
            $0.migrationService.send = { _ in }
        }

        // When
        await store.send(.appLock(.view(.scenePhaseChanged(.active))))

        // Then
        await store.receive(\.appLock.delegate.didBecomeActive) {
            $0.orders.list.dateContext = OrderDateContext(now: nextDay, calendar: calendar)
        }
        await store.receive(\.launch.dailyComparisonRequested)
        await RootFeatureTestSupport.receiveLedgerRefreshRequests(in: store)
        await store.finish()
    }

    /// 驗證帳本變更後訂單重新讀取失敗，回到前景時補讀一次而顯示新內容，已經是最新的內容不再讀取
    @Test(.timeLimit(.minutes(1)))
    func appLock_訂單重讀失敗後回到前景_補讀一次並顯示新內容() async {
        // Given
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.orders.list.dateContext = OrderDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        initial.orders.load.$hasLoaded.withLock {
            $0 = true
        }
        let changes = FakeLedgerChanges()
        let latest = LedgerOrder.fixture(id: "A1")
        let latestReady = Signal()
        let reads = LockIsolated(0)
        let fetch: OrderService.FetchOrders = { () throws(PersistenceError) in
            let read = reads.withValue {
                $0 += 1
                return $0
            }
            guard read > 1 else {
                throw .fetchFailed(underlying: TestErrors.makeUnderlyingError(message: "read"))
            }
            // 訂單是共用引用，太早寫入會被算進前面的事件
            await latestReady.wait()
            return [latest]
        }
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.ledgerChangeClient = changes.client
            $0.biometricAuthService.biometryType = {
                .unavailable
            }
            $0.migrationService.send = { _ in }
            $0.orderService.fetchOrders = fetch
        }
        changes.advance()
        await store.send(.launch(.delegate(.ledgerChanged(sequence: 1))))
        await receiveOrderRefresh(in: store)
        await store.receive(\.orders.load.loadResponse) {
            _ = $0.orders.load.refreshGate.finishRead(
                sequence: 1,
                currentSequence: 1,
                isFirstLoad: false,
                isSuccess: false
            )
        }

        // When
        await store.send(.appLock(.view(.scenePhaseChanged(.active))))

        // Then
        await store.receive(\.appLock.delegate.didBecomeActive)
        await store.receive(\.launch.dailyComparisonRequested)
        await receiveOrderRefresh(in: store)
        latestReady.send()
        await store.receive(\.orders.load.loadResponse) {
            $0.orders.load.$orders.withLock {
                $0 = [latest]
            }
        }
        await store.receive(\.orders.load.delegate.contentApplied)
        await store.send(.appLock(.view(.scenePhaseChanged(.active))))
        await store.receive(\.appLock.delegate.didBecomeActive)
        await store.receive(\.launch.dailyComparisonRequested)
        await RootFeatureTestSupport.receiveLedgerRefreshRequests(in: store)
        await store.finish()
        #expect(reads.value == 2)
    }

    /// 驗證開團第一次讀取失敗後回到前景時再讀一次，沒有失敗過時不提早讀取
    ///
    /// - Parameter hasFailed: 開團第一次讀取是否失敗過
    @Test(arguments: [true, false])
    func didBecomeActive_開團第一次讀取失敗過_再讀一次(hasFailed: Bool) async {
        // Given
        let campaign = Campaign.fixture(id: "C1", name: "四月韓國團", openDate: TestEnvironment.fixedNow)
        let campaignsReady = Signal()
        let reads = LockIsolated(0)
        var initial = RootFeatureTestSupport.makeIsolatedRootState()
        initial.orders.list.dateContext = OrderDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        initial.campaignLoad.hasFirstLoadFailed = hasFailed
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.biometricAuthService.biometryType = {
                .unavailable
            }
            $0.migrationService.send = { _ in }
            $0.campaignService.fetchCampaigns = {
                reads.withValue {
                    $0 += 1
                }
                // 訂單的開團是共用引用，太早寫入會被算進前面的事件
                await campaignsReady.wait()
                return [campaign]
            }
        }

        // When
        await store.send(.appLock(.view(.scenePhaseChanged(.active))))

        // Then
        await store.receive(\.appLock.delegate.didBecomeActive)
        await store.receive(\.launch.dailyComparisonRequested)
        if hasFailed {
            await store.receive(\.campaignLoad.loadRequested) {
                $0.campaignLoad.isLoading = true
                $0.campaignLoad.hasFirstLoadFailed = false
                $0.campaignLoad.refreshGate.beginRead(sequence: 0)
            }
        }
        await RootFeatureTestSupport.receiveLedgerRefreshRequests(in: store)
        campaignsReady.send()
        if hasFailed {
            await store.receive(\.campaignLoad.campaignsResponse) {
                $0.campaignLoad.isLoading = false
                $0.campaignLoad.hasLoaded = true
                $0.campaignLoad.campaigns = [campaign]
                $0.orders.$campaigns.withLock {
                    $0 = [campaign]
                }
            }
        }
        await store.finish()
        #expect(reads.value == (hasFailed ? 1 : 0))
    }

    /// 驗證停在前景跨午夜時，收到系統的重大時間變更通知後，根畫面就更新訂單的日期脈絡，不必等訂單分頁重新出現
    @Test
    func task_停在前景跨日_訂單日期脈絡改為新的一天() async {
        // Given
        let timeChanges = AsyncStream<Void>.makeStream()
        let calendar = TestEnvironment.fixedCalendar()
        let midnight = Date(timeIntervalSince1970: 1_778_630_400) // 2026-05-13 00:00 UTC
        var initial = makeRecordedDateState(
            recordedDate: Date(timeIntervalSince1970: 1_778_629_800), // 2026-05-12 23:50 UTC
            calendar: calendar
        )
        RootFeatureTestSupport.placeTabStores(in: &initial)
        initial.campaignLoad.hasLoaded = true
        initial.orders.load.$hasLoaded.withLock {
            $0 = true
        }
        initial.more.catalog.hasLoaded = true
        let currencyRelease = AsyncStream<Void>.makeStream()
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(midnight)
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
        await store.send(.view(.task))

        // Then
        await RootFeatureTestSupport.receiveLaunchLoadRequests(in: store)
        currencyRelease.continuation.finish()
        await store.receive(\.launch.currencyCodesResponse.success, [])
        timeChanges.continuation.yield(())
        timeChanges.continuation.finish()
        await store.receive(\.launch.delegate.significantTimeChanged) {
            $0.orders.list.dateContext = OrderDateContext(now: midnight, calendar: calendar)
        }
        await store.finish()
    }

    /// 驗證跨月回到前景時，因這次刷新才被本月篩選排除的目前訂單詳情會清空
    @Test
    func appLock_跨月後回到前景_清空被本月篩選排除的訂單詳情() async {
        // Given
        let calendar = TestEnvironment.fixedCalendar()
        let initial = makeDateFilteredDetailState()
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(Self.mayFirst)
            $0.biometricAuthService.biometryType = {
                .unavailable
            }
            $0.migrationService.send = { _ in }
        }

        // When
        await store.send(.appLock(.view(.scenePhaseChanged(.active))))

        // Then
        await store.receive(\.appLock.delegate.didBecomeActive) {
            $0.orders.list.dateContext = OrderDateContext(now: Self.mayFirst, calendar: calendar)
            $0.orders.detail.path.removeAll()
        }
        await store.receive(\.launch.dailyComparisonRequested)
        await RootFeatureTestSupport.receiveLedgerRefreshRequests(in: store)
        await store.finish()
        #expect(store.state.orders.detail.path.isEmpty)
    }

    /// 驗證收到系統重大時間變更且跨月時，因這次刷新才被本月篩選排除的目前訂單詳情會清空
    @Test
    func launch_系統時間變更跨月_清空被本月篩選排除的訂單詳情() async {
        // Given
        let calendar = TestEnvironment.fixedCalendar()
        let initial = makeDateFilteredDetailState()
        let store = TestStore(initialState: initial) {
            RootFeature()
        } withDependencies: {
            $0.date = .constant(Self.mayFirst)
        }

        // When
        await store.send(.launch(.delegate(.significantTimeChanged))) {
            $0.orders.list.dateContext = OrderDateContext(now: Self.mayFirst, calendar: calendar)
            $0.orders.detail.path.removeAll()
        }

        // Then
        await store.finish()
        #expect(store.state.orders.detail.path.isEmpty)
    }
}

// MARK: - Private Method

private extension RootFeatureForegroundTests {

    /// 接收更新帳本內容的要求；訂單不是最新的，所以會開始讀取變更序號 1 的內容
    ///
    /// - Parameter store: 只有訂單載入過的測試 `store`
    func receiveOrderRefresh(in store: TestStoreOf<RootFeature>) async {
        await store.receive(\.orders.rootRequest.refresh)
        await store.receive(\.campaignLoad.refreshRequested)
        await store.receive(\.more.catalogRefreshRequested)
        await store.receive(\.orders.load.refreshRequested) {
            $0.orders.load.refreshGate.beginRead(sequence: 1)
        }
        await store.receive(\.more.catalog.refreshRequested)
    }

    /// 建立訂單清單已記下指定日期與行事曆的根狀態，供日期刷新測試使用
    ///
    /// - Parameters:
    ///   - recordedDate: 訂單清單先前記錄的現在時間
    ///   - calendar: 訂單清單先前記錄的行事曆
    /// - Returns: 帶有日期資訊的根狀態
    func makeRecordedDateState(recordedDate: Date, calendar: Calendar) -> RootFeature.State {
        var state = RootFeature.State()
        state.orders.list.dateContext = OrderDateContext(now: recordedDate, calendar: calendar)
        return state
    }

    /// 建立開著 `BL-2604-017` 詳情、套用本月篩選且日期脈絡停在 2026-04-29 的根狀態
    ///
    /// - Returns: 跨到下月後詳情會被本月篩選排除的根狀態
    func makeDateFilteredDetailState() -> RootFeature.State {
        let calendar = TestEnvironment.fixedCalendar()
        let aprilTwentyNinth = Date(timeIntervalSince1970: 1_777_420_800) // 2026-04-29 00:00 UTC
        var state = RootFeature.State()
        state.orders = OrdersFeatureTestSupport.makeState(orders: [
            LedgerOrder.fixture(
                id: "BL-2604-017",
                date: Date(timeIntervalSince1970: 1_776_988_800)
            ),
        ])
        state.orders.refreshDateContext(now: aprilTwentyNinth, calendar: calendar)
        state.orders.list.selectedDatePeriod = .thisMonth
        state.orders.detail.showDetail(orderID: "BL-2604-017")
        return state
    }
}
