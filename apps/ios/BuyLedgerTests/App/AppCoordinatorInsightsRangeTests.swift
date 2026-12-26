//
//  AppCoordinatorInsightsRangeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// 切換分頁時分析的趨勢期間維持不變的單元測試
@MainActor
struct AppCoordinatorInsightsRangeTests {

    /// 所有視窗共用的物件替身
    private let support = AppCoordinatorTestSupport()

    // spectra-scenario: campaign-analytics-surfaces / Range persists across navigating away and back
    // spectra-scenario: campaign-analytics-surfaces / Range persists across iPad sidebar switches
    /// 驗證選擇期間後切到其他目的地再回來，分析仍是同一個 Store 與期間
    ///
    /// iPad 側邊欄和 iPhone 分頁列是同一組目的地，都經由 `AppCoordinator.select`
    ///
    /// - Parameter destination: 離開分析後前往的目的地
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test(
        "離開分析再回來仍是選取的期間",
        arguments: [RootTab.dashboard, .orders, .campaigns, .more]
    )
    func select_離開分析再回來_保留選取的期間(destination: RootTab) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let coordinator = makeCoordinator(
                insights: InsightsStoreFactory(environment: environment)
            )
            coordinator.select(.insights)
            let handle = try #require(coordinator.insights.root)
            handle.host.send(SharedPresentation.insights.InsightsIntent.ScreenAppeared.shared)
            handle.host.send(
                SharedPresentation.insights.InsightsIntent.RangeSelected(range: .SIX_MONTHS)
            )

            // When
            coordinator.select(destination)
            coordinator.select(.insights)
            coordinator.insights.root?.host.send(
                SharedPresentation.insights.InsightsIntent.ScreenAppeared.shared
            )

            // Then
            #expect(coordinator.insights.root === handle)
            #expect(coordinator.insights.root?.host.viewState.selectedRange == .sixMonths)
            coordinator.insights.close()
        }
    }
}

// MARK: - Private Method

private extension AppCoordinatorInsightsRangeTests {

    /// 開一個分析使用指定工廠、其他畫面使用替身的視窗
    ///
    /// - Parameter insights: 分析頁的工廠
    /// - Returns: 資料可以使用、常駐分頁的 Store 已經建立的 Coordinator
    func makeCoordinator(insights: InsightsStoreFactory) -> AppCoordinator {
        let shared = support.dependencies
        var factories = shared.factories
        factories.insights = insights
        let coordinator = AppCoordinator(
            dependencies: AppCoordinator.Dependencies(
                session: shared.session,
                factories: factories,
                languageSetting: shared.languageSetting,
                activeWindow: shared.activeWindow,
                photoService: shared.photoService,
                photoLoader: shared.photoLoader,
                appVersion: shared.appVersion,
                clock: shared.clock
            )
        )
        coordinator.dataAvailabilityChanged()
        return coordinator
    }
}
