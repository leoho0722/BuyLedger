//
//  ResidentTabsPerformanceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Darwin
import SwiftUI
import UIKit
import XCTest

@testable import BuyLedger

/// 常駐分頁的效能測試：帳本改變時，不在畫面上的總覽、開團與分析多用多少時間
///
/// - Note: 門檻只適用最佳化建置，執行方式見 `apps/ios/README.md`
@MainActor
final class ResidentTabsPerformanceTests: XCTestCase {

    // MARK: - Properties

    /// 計時用的時鐘，不受系統時間調整影響
    private static let clock = ContinuousClock()

    /// 訂單的數量
    private static let orderCount = 2_000

    /// 開團與商品類別各自的數量，訂單輪流使用
    private static let groupCount = 20

    /// 相鄰兩筆訂單的間隔，2,000 筆涵蓋約一年
    private static let orderInterval: TimeInterval = 15_000

    /// 最新一筆訂單的時間，和測試用共用資料庫的現在時間相同
    private nonisolated static let newestOrderTime = Date(timeIntervalSince1970: 1_700_000_000)

    /// 計入統計的次數，另外多做一次暖機
    private static let roundCount = 20

    /// 每次改變訂單或切換分頁之後，等待畫面更新完的時間
    private static let settlingTime = Duration.seconds(1)

    /// 相鄰兩次按鍵的間隔
    private static let keystrokeInterval = Duration.milliseconds(100)

    /// 改變訂單之後立刻輸入的搜尋文字
    private static let query = "cust"

    /// 不在畫面上的分頁讓一次改變多用的處理器時間上限
    private static let hiddenTabsThreshold = Duration.milliseconds(100)

    // MARK: - Test Method

    /// 驗證 2,000 筆訂單時，改變訂單不讓不在畫面上的分頁重算，回到總覽才更新，多用的時間不超過門檻
    ///
    /// 比較同一個畫面的兩種情形：四個分頁都讀取資料庫，以及只有訂單分頁讀取
    ///
    /// - Throws: 建立資料庫、寫入訂單、顯示畫面或寫出結果失敗時丟出錯誤
    func testLedgerChange_其他分頁不在畫面上_回來才重算而且多用的時間不超過門檻() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor [self] environment in
            // Given
            let service = try await makeLedger(environment)
            let live = AppStoreFactories.live(environment: environment.object)

            // When
            let ordersOnly = try await measure(
                factories: withFixedHiddenTabs(live),
                service: service
            )
            let allTabs = try await measure(factories: live, service: service)

            // Then
            try record("只有訂單分頁", ordersOnly)
            try record("四個分頁", allTabs)
            XCTAssertEqual(ordersOnly.hiddenTabChangeCount, 0)
            XCTAssertEqual(allTabs.hiddenTabChangeCount, 0)
            XCTAssertFalse(ordersOnly.isUpdatedAfterReturning)
            XCTAssertTrue(allTabs.isUpdatedAfterReturning)
            XCTAssertLessThanOrEqual(
                median(allTabs.processTimes) - median(ordersOnly.processTimes),
                Self.hiddenTabsThreshold
            )
        }
    }
}

// MARK: - Nested Types

private extension ResidentTabsPerformanceTests {

    /// 一種情形的量測結果
    struct Measurement {

        /// 每次改變訂單到畫面更新完，整個行程用掉的處理器時間，包含寫入
        var processTimes: [Duration] = []

        /// 同一段時間內主執行緒實際執行的時間
        var busyTimes: [Duration] = []

        /// 改變訂單之後立刻輸入，每次按鍵從送出到返回的時間
        var sends: [Duration] = []

        /// 每次按鍵到下一次按鍵之間，主執行緒實際執行的時間
        var typingBusyTimes: [Duration] = []

        /// 改變訂單之後，不在畫面上的總覽、開團或分析也換了內容的次數，包含暖機
        var hiddenTabChangeCount = 0

        /// 最後一次改變訂單後回到總覽，內容是否換成新的
        var isUpdatedAfterReturning = false
    }

    /// 不在畫面上的三個常駐分頁目前的內容
    struct HiddenTabContent: Equatable {

        /// 總覽
        let dashboard: DashboardViewState.Content?

        /// 開團清單
        let campaigns: CampaignListViewState.Content?

        /// 分析
        let insights: InsightsViewState.Content?
    }

    /// 一種情形印出的內容，時間的單位是毫秒
    struct MeasurementReport: Encodable {

        /// 量測的情形
        let label: String

        /// 訂單的數量
        let orderCount: Int

        /// 整個行程處理器時間的中位數
        let processMedian: Double

        /// 整個行程處理器時間的第 95 百分位
        let processP95: Double

        /// 主執行緒執行時間的中位數
        let busyMedian: Double

        /// 主執行緒執行時間的第 95 百分位
        let busyP95: Double

        /// 送出時間的第 95 百分位
        let sendP95: Double

        /// 按鍵期間主執行緒執行時間的第 95 百分位
        let typingBusyP95: Double
    }
}

// MARK: - Computed Properties

private extension ResidentTabsPerformanceTests {

    /// 主執行緒到目前為止實際執行的時間，不含等待
    var mainThreadTime: Duration {
        .nanoseconds(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID))
    }

    /// 整個行程到目前為止用掉的處理器時間
    var processTime: Duration {
        .nanoseconds(clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID))
    }
}

// MARK: - Private Method

private extension ResidentTabsPerformanceTests {

    /// 寫入開團與訂單，每筆訂單屬於一個開團與一個商品類別
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 寫入完成的訂單服務
    /// - Throws: 寫入失敗時丟出錯誤
    func makeLedger(
        _ environment: KotlinReference<SharedEnvironment>
    ) async throws -> OrderService {
        let campaigns = SharedCampaignTestAccess(environment: environment).service
        for index in 0..<Self.groupCount {
            try await campaigns.saveCampaign(
                .fixture(
                    id: "campaign-\(index)",
                    name: "開團 \(index)",
                    openDate: Self.newestOrderTime.addingTimeInterval(-86_400 * Double(index))
                )
            )
        }
        let orders = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() }).service
        for index in 0..<Self.orderCount {
            try await orders.createOrder(makeOrder(at: index))
        }
        return orders
    }

    /// 建立日期依序往前的訂單，每筆有三項商品
    ///
    /// - Parameter index: 訂單的順序
    /// - Returns: 訂單
    func makeOrder(at index: Int) -> LedgerOrder {
        .fixture(
            id: String(format: "A%04d", index),
            customer: LedgerCustomer(
                name: "customer \(index % 40)",
                initials: "客戶",
                tier: .regular
            ),
            status: .delivered,
            currency: .jpy,
            date: Self.newestOrderTime.addingTimeInterval(-Self.orderInterval * Double(index)),
            items: (0..<3).map { itemIndex in
                LedgerOrderItem(
                    id: UUID(),
                    name: "商品 \(index)-\(itemIndex)",
                    quantity: itemIndex + 1,
                    unitPrice: Decimal(1_280 + index)
                )
            },
            itemCost: Decimal(7_680 + index * 6),
            internationalShipping: 320,
            chargedAmount: Decimal(9_800 + index * 7),
            orderSource: "",
            categories: ["類別 \(index % Self.groupCount)"],
            paymentMethod: "",
            campaignNames: ["開團 \(index % Self.groupCount)"]
        )
    }

    /// 訂單分頁讀取資料庫，其他常駐分頁改成固定內容
    ///
    /// - Parameter factories: 都讀取資料庫的工廠
    /// - Returns: 總覽、開團與分析不會重算的工廠
    func withFixedHiddenTabs(_ factories: AppStoreFactories) -> AppStoreFactories {
        var factories = factories
        factories.dashboard = .previewValue
        factories.campaignList = .previewValue
        factories.insights = .previewValue
        return factories
    }

    /// 讀取不在畫面上的三個常駐分頁目前的內容
    ///
    /// - Parameter coordinator: 根畫面的 Coordinator
    /// - Returns: 總覽、開團與分析的內容
    func hiddenTabContent(of coordinator: AppCoordinator) -> HiddenTabContent {
        HiddenTabContent(
            dashboard: coordinator.dashboard.root?.host.viewState.content,
            campaigns: coordinator.campaigns.list?.host.viewState.content,
            insights: coordinator.insights.root?.host.viewState.content
        )
    }

    /// 顯示正式的根畫面，逐一看過四個常駐分頁後停在訂單分頁，再反覆改變一筆訂單並輸入搜尋文字
    ///
    /// - Parameters:
    ///   - factories: 建立各畫面共用 Store 的工廠
    ///   - service: 寫入同一個資料庫的訂單服務
    /// - Returns: 量測結果
    /// - Throws: 顯示畫面、寫入訂單失敗，或等待時被取消則丟出錯誤
    func measure(
        factories: AppStoreFactories,
        service: OrderService
    ) async throws -> Measurement {
        let coordinator = AppCoordinator(dependencies: makeDependencies(factories: factories))
        let window = try await ViewLayoutMeasurementSupport.show(
            RootView(coordinator: coordinator)
        )
        for tab in [RootTab.dashboard, .campaigns, .insights, .orders] {
            coordinator.select(tab)
            try await Self.clock.sleep(for: Self.settlingTime)
        }
        let list = try XCTUnwrap(coordinator.orders.list)
        XCTAssertEqual(list.host.viewState.itemCount, Self.orderCount)
        let orderID = try XCTUnwrap(list.host.viewState.items.first?.id)
        let statuses: [OrderStatus] = [.delivered, .cancelled]
        var measurement = Measurement()

        for round in 0...Self.roundCount {
            let hiddenContent = hiddenTabContent(of: coordinator)
            let processStart = processTime
            let busyStart = mainThreadTime
            _ = try await service.updateStatus(
                [SeenOrder(id: orderID, status: statuses[0])],
                statuses[1]
            )
            try await Self.clock.sleep(for: Self.settlingTime)
            let usedProcessTime = processTime - processStart
            let usedBusyTime = mainThreadTime - busyStart
            if hiddenTabContent(of: coordinator) != hiddenContent {
                measurement.hiddenTabChangeCount += 1
            }
            _ = try await service.updateStatus(
                [SeenOrder(id: orderID, status: statuses[1])],
                statuses[0]
            )
            let typing = try await typeQuery(in: list)
            // 第一次是暖機
            if round > 0 {
                measurement.processTimes.append(usedProcessTime)
                measurement.busyTimes.append(usedBusyTime)
                measurement.sends += typing.sends
                measurement.typingBusyTimes += typing.busyTimes
            }
        }

        let staleOverview = coordinator.dashboard.root?.host.viewState.content
        _ = try await service.updateStatus(
            [SeenOrder(id: orderID, status: statuses[0])],
            statuses[1]
        )
        coordinator.select(.dashboard)
        try await Self.clock.sleep(for: Self.settlingTime)
        measurement.isUpdatedAfterReturning =
            coordinator.dashboard.root?.host.viewState.content != staleOverview
        _ = try await service.updateStatus(
            [SeenOrder(id: orderID, status: statuses[1])],
            statuses[0]
        )

        window.isHidden = true
        window.rootViewController = nil
        return measurement
    }

    /// 逐字輸入搜尋文字再逐字刪除，每個前綴都符合全部的訂單
    ///
    /// - Parameter list: 顯示中的訂單清單
    /// - Returns: 每次按鍵的送出時間，以及到下一次按鍵之前主執行緒執行的時間
    /// - Throws: 等待下一次按鍵時被取消則丟出錯誤
    func typeQuery(
        in list: OrderListStoreFactory.Handle
    ) async throws -> (sends: [Duration], busyTimes: [Duration]) {
        let lengths = Array(1...Self.query.count) + (0..<Self.query.count).reversed()
        var sends: [Duration] = []
        var busyTimes: [Duration] = []
        for length in lengths {
            let busyStart = mainThreadTime
            let start = Self.clock.now
            list.host.send(
                SharedPresentation.orderlist.OrderListIntent.SearchTextChanged(
                    text: String(Self.query.prefix(length))
                )
            )
            sends.append(start.duration(to: Self.clock.now))
            try await Self.clock.sleep(until: start + Self.keystrokeInterval)
            busyTimes.append(mainThreadTime - busyStart)
        }
        try await Self.clock.sleep(for: Self.settlingTime)
        return (sends, busyTimes)
    }

    /// 建立主內容可以直接出現的共用物件
    ///
    /// - Parameter factories: 建立各畫面共用 Store 的工廠
    /// - Returns: 交給視窗的共用物件
    func makeDependencies(factories: AppStoreFactories) -> AppCoordinator.Dependencies {
        AppCoordinator.Dependencies(
            session: AppSession(
                storeFactory: .previewValue,
                scenePhase: .active,
                migrationService: .previewValue,
                currencyMetadataService: .previewValue,
                notifyForeground: {},
                now: { Self.newestOrderTime }
            ),
            factories: factories,
            languageSetting: AppLanguageSetting(language: .traditionalChinese),
            activeWindow: ActiveWindowTracker(),
            photoService: .previewValue,
            photoLoader: .fixed(),
            appVersion: "1.0",
            clock: Self.clock
        )
    }

    /// 取第 95 百分位，也就是至少 95% 的值不超過它
    ///
    /// - Parameter values: 至少一個值
    /// - Returns: 第 95 百分位
    func percentile95(_ values: [Duration]) -> Duration {
        values.sorted()[(values.count * 95 + 99) / 100 - 1]
    }

    /// 取中位數，偶數個時取中間偏小的一個
    ///
    /// - Parameter values: 至少一個值
    /// - Returns: 中位數
    func median(_ values: [Duration]) -> Duration {
        values.sorted()[(values.count - 1) / 2]
    }

    /// 換算成毫秒，留三位小數
    ///
    /// - Parameter duration: 要換算的時間
    /// - Returns: 毫秒
    func milliseconds(_ duration: Duration) -> Double {
        (duration / .microseconds(1)).rounded() / 1_000
    }

    /// 把一種情形的結果以一行 JSON 印到測試紀錄
    ///
    /// - Parameters:
    ///   - label: 量測的情形
    ///   - measurement: 量測結果
    /// - Throws: 結果不能寫成 JSON 時丟出錯誤
    func record(_ label: String, _ measurement: Measurement) throws {
        let report = MeasurementReport(
            label: label,
            orderCount: Self.orderCount,
            processMedian: milliseconds(median(measurement.processTimes)),
            processP95: milliseconds(percentile95(measurement.processTimes)),
            busyMedian: milliseconds(median(measurement.busyTimes)),
            busyP95: milliseconds(percentile95(measurement.busyTimes)),
            sendP95: milliseconds(percentile95(measurement.sends)),
            typingBusyP95: milliseconds(percentile95(measurement.typingBusyTimes))
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(report)
        print("[Performance] \(String(decoding: data, as: UTF8.self))")
    }
}
