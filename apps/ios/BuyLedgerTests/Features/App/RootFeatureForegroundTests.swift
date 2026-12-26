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

/// `RootFeature` 的單元測試，以 TestStore 驗證回到前景、跨午夜與系統時間變更時，App 鎖定的辨識類型，以及開團與訂單的日期脈絡同步更新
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
        initial.campaigns.list.dateContext = CampaignDateContext(
            now: Date(timeIntervalSince1970: 1_777_420_800), // 2026-04-29 00:00 UTC
            calendar: staleCalendar
        )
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
            $0.campaigns.list.dateContext = CampaignDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
            $0.orders.list.dateContext = OrderDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
        }
        await store.receive(\.launch.dailyComparisonRequested)
        await store.finish()
        #expect(store.state.appLock.biometryType == .faceID)
        #expect(store.state.more.path == initial.more.path)
        #expect(factory.closeCounts == [0])
        #expect(store.state.preferences == initial.preferences)
    }

    /// 驗證跨午夜回到前景時，開團列表的日期標題依新的一天重算，例如「昨天」與更早的日期，開團資料保留且不重新載入
    ///
    /// - Throws: 開團列表的日期資訊不存在時由 `try #require` 丟出
    @Test
    func appLock_跨午夜後回到前景_開團日期脈絡改為新的一天() async throws {
        // Given
        var calendar = TestEnvironment.fixedCalendar()
        calendar.firstWeekday = 2
        let locale = Locale(identifier: "zh-Hant_TW")
        let nextDay = Date(timeIntervalSince1970: 1_778_632_200) // 2026-05-13 00:30 UTC
        let campaigns = [
            Campaign.fixture(
                id: "MAY12",
                openDate: Date(timeIntervalSince1970: 1_778_544_000), // 2026-05-12 00:00 UTC
                closeDate: Date(timeIntervalSince1970: 1_778_544_000)
            ),
            Campaign.fixture(id: "Y", openDate: Date(timeIntervalSince1970: 1_778_457_600)),
        ]
        let initial = makeCampaignDateState(
            campaigns: campaigns,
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
            $0.campaigns.list.dateContext = CampaignDateContext(now: nextDay, calendar: calendar)
            $0.orders.list.dateContext = OrderDateContext(now: nextDay, calendar: calendar)
        }
        await store.receive(\.launch.dailyComparisonRequested)
        await store.finish()
        let context = try #require(store.state.campaigns.list.dateContext)
        let style = CampaignSectionTitleFormatStyle(
            now: context.now,
            calendar: context.calendar,
            locale: locale
        )
        let titles = store.state.campaigns.list.dateSections.map { style.format($0.title) }
        #expect(titles == ["昨天", "5月11日週一"])
        #expect(store.state.campaigns.campaigns == campaigns)
    }

    /// 驗證停在前景跨午夜時，收到系統的重大時間變更通知後，根畫面就更新開團與訂單的日期脈絡，不必等開團列表重新出現
    ///
    /// - Throws: 開團列表的日期資訊不存在時由 `try #require` 丟出
    @Test
    func task_停在前景跨日_開團日期脈絡改為新的一天() async throws {
        // Given
        let timeChanges = AsyncStream<Void>.makeStream()
        let calendar = TestEnvironment.fixedCalendar()
        let locale = Locale(identifier: "zh-Hant_TW")
        let midnight = Date(timeIntervalSince1970: 1_778_630_400) // 2026-05-13 00:00 UTC
        let campaign = Campaign.fixture(openDate: Date(timeIntervalSince1970: 1_778_544_000))
        var initial = makeCampaignDateState(
            campaigns: [campaign],
            recordedDate: Date(timeIntervalSince1970: 1_778_629_800), // 2026-05-12 23:50 UTC
            calendar: calendar
        )
        RootFeatureTestSupport.placeTabStores(in: &initial)
        initial.selectedTab = .campaigns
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
            $0.campaigns.list.dateContext = CampaignDateContext(now: midnight, calendar: calendar)
            $0.orders.list.dateContext = OrderDateContext(now: midnight, calendar: calendar)
        }
        await store.finish()
        let context = try #require(store.state.campaigns.list.dateContext)
        let style = CampaignSectionTitleFormatStyle(
            now: context.now,
            calendar: context.calendar,
            locale: locale
        )
        let titles = store.state.campaigns.list.dateSections.map { style.format($0.title) }
        #expect(titles == ["昨天"])
        #expect(store.state.campaigns.campaigns == [campaign])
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
            $0.campaigns.list.dateContext = CampaignDateContext(
                now: Self.mayFirst,
                calendar: calendar
            )
            $0.orders.list.dateContext = OrderDateContext(now: Self.mayFirst, calendar: calendar)
            $0.orders.detail.path.removeAll()
        }
        await store.receive(\.launch.dailyComparisonRequested)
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
            $0.campaigns.list.dateContext = CampaignDateContext(
                now: Self.mayFirst,
                calendar: calendar
            )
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

    /// 建立已載入開團的根狀態，開團列表記下指定的日期與行事曆，供日期刷新測試使用
    ///
    /// - Parameters:
    ///   - campaigns: 列表已載入的開團
    ///   - recordedDate: 開團列表先前記錄的現在時間
    ///   - calendar: 開團列表先前記錄的行事曆
    /// - Returns: 帶有開團與日期資訊的根狀態
    func makeCampaignDateState(
        campaigns: [Campaign],
        recordedDate: Date,
        calendar: Calendar
    ) -> RootFeature.State {
        var state = RootFeature.State()
        state.campaigns.$campaigns.withLock { $0 = campaigns }
        state.campaigns.load.$hasLoaded.withLock {
            $0 = true
        }
        state.campaigns.list.dateContext = CampaignDateContext(
            now: recordedDate,
            calendar: calendar
        )
        return state
    }

    /// 建立開著 `BL-2604-017` 詳情、套用本月篩選且日期脈絡停在 2026-04-29 的根狀態
    ///
    /// - Returns: 跨到下月後詳情會被本月篩選排除的根狀態
    func makeDateFilteredDetailState() -> RootFeature.State {
        let calendar = TestEnvironment.fixedCalendar()
        let aprilTwentyNinth = Date(timeIntervalSince1970: 1_777_420_800) // 2026-04-29 00:00 UTC
        var state = makeCampaignDateState(
            campaigns: [],
            recordedDate: aprilTwentyNinth,
            calendar: calendar
        )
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
