//
//  SharedStoreHostPerformanceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedInteropProbe
import BuyLedgerSharedPresentation
import Darwin
import SwiftUI
import UIKit
import XCTest

@testable import BuyLedger

/// 宿主的效能測試：大量資料的清單逐字輸入搜尋文字，以及客戶頁第一次讀取與訂單改變後的更新
///
/// - Note: 門檻只適用最佳化建置，執行方式見 `apps/ios/README.md`
@MainActor
final class SharedStoreHostPerformanceTests: XCTestCase {

    // MARK: - Properties

    /// 計時用的時鐘，不受系統時間調整影響
    private static let clock = ContinuousClock()

    /// 相鄰兩次按鍵的間隔
    private static let keystrokeInterval = Duration.milliseconds(100)

    /// 每一輪輸入再逐字刪除的搜尋文字
    private static let query = "customer 1"

    /// 輸入的輪數，第一輪是暖機，不計入統計
    private static let roundCount = 5

    /// 邊輸入邊重建全部的列的次數
    private static let rebuildCount = 10

    /// 客戶頁量測的訂單數量
    private static let orderCount = 500

    /// 客戶頁量測的客戶數量
    private static let customerCount = 80

    /// 客戶頁計入統計的次數，另外多做一次暖機
    private static let customersRoundCount = 20

    /// 從建立客戶頁到有第一份內容的時間上限
    private static let firstContentThreshold = Duration.milliseconds(100)

    /// 驗證沿用對映過的列時，2,000 列的送出時間不超過門檻
    ///
    /// - Throws: 建立 Store、顯示畫面或寫出結果失敗時丟出錯誤
    func testSend_沿用對映過的列_送出時間不超過門檻() async throws {
        // When
        let result = try await typeQuery(rowCount: 2_000)

        // Then
        try record("2,000 列", rowCount: 2_000, result)
        XCTAssertEqual(result.mappingCount, 100)
        XCTAssertEqual(result.rowCounts, expectedRowCounts(total: 2_000, matching: 507))
        XCTAssertLessThanOrEqual(percentile95(result.sends), sendThreshold)
    }

    /// 記錄 240 列的送出時間作為對照，只檢查對映次數與符合的筆數
    ///
    /// - Throws: 建立 Store、顯示畫面或寫出結果失敗時丟出錯誤
    func testSend_240列_記錄送出時間作為對照() async throws {
        // When
        let result = try await typeQuery(rowCount: 240)

        // Then
        try record("240 列對照", rowCount: 240, result)
        XCTAssertEqual(result.mappingCount, 100)
        XCTAssertEqual(result.rowCounts, expectedRowCounts(total: 240, matching: 62))
    }

    /// 驗證 5,000 列邊輸入邊重建 10 次，第 10 次之後的記憶體用量和第 2 次相差不到一次重建增加的量
    ///
    /// - Throws: 建立 Store、顯示畫面或寫出結果失敗時丟出錯誤
    func testSend_5000列邊輸入邊重建_記憶體不持續增加() async throws {
        // When
        let result = try await typeWhileRebuilding(rowCount: 5_000)

        // Then
        try record("邊輸入邊重建", rowCount: 5_000, result)
        XCTAssertEqual(result.rowCounts, Array(repeating: 5_000, count: 10))
        let growth = result.settledBytes[9] - result.settledBytes[1]
        XCTAssertLessThan(growth, result.peakBytes[0])
    }

    /// 驗證 500 筆訂單、80 位客戶時，從建立客戶頁到有第一份內容的時間不超過門檻
    ///
    /// - Throws: 建立資料庫、寫入訂單、顯示畫面或寫出結果失敗時丟出錯誤
    func testCustomers_開啟客戶頁_第一份內容的時間不超過門檻() async throws {
        // Given
        try await withCustomersLedger { [self] environment, _ in
            var waits: [Duration] = []

            // When
            for round in 0...Self.customersRoundCount {
                let start = Self.clock.now
                let handle = CustomersStoreFactory(environment: environment).make()
                let window = try await showCustomers(handle)
                let customers = await waitForCustomers(in: handle.host) { !$0.isEmpty }
                let wait = start.duration(to: Self.clock.now)
                XCTAssertEqual(customers.count, Self.customerCount)
                hide(window)
                XCTAssertEqual(handle.close(), [])
                // 第一次是暖機
                if round > 0 {
                    waits.append(wait)
                }
            }

            // Then
            try printReport(
                FirstContentReport(
                    label: "客戶頁第一份內容",
                    orderCount: Self.orderCount,
                    p95: milliseconds(percentile95(waits)),
                    max: milliseconds(waits.max() ?? .zero)
                )
            )
            XCTAssertLessThanOrEqual(percentile95(waits), Self.firstContentThreshold)
        }
    }

    /// 記錄 500 筆訂單、80 位客戶時，寫入一筆訂單後客戶頁更新的時間，只檢查每次都有更新
    ///
    /// - Throws: 建立資料庫、寫入或讀取訂單、顯示畫面或寫出結果失敗時丟出錯誤
    func testCustomers_寫入一筆訂單_記錄畫面更新的時間() async throws {
        // Given
        try await withCustomersLedger { [self] environment, service in
            let ledger = KotlinReference(environment.object.orderLedger())
            let handle = CustomersStoreFactory(environment: environment).make()
            let window = try await showCustomers(handle)
            _ = await waitForCustomers(in: handle.host) { !$0.isEmpty }
            var result = CustomersUpdateResult()

            // When
            for round in 0...Self.customersRoundCount {
                let index = Self.orderCount + round
                let expectedCount = 1 + (Self.orderCount + round) / Self.customerCount
                let order = makeCustomerOrder(at: index)
                try await service.createOrder(order)
                let busyStart = mainThreadTime
                let start = Self.clock.now
                _ = await waitForCustomers(in: handle.host) { customers in
                    customers.contains {
                        $0.name == order.customer.name && $0.orderCount == expectedCount
                    }
                }
                let updateTime = start.duration(to: Self.clock.now)
                try await Self.clock.sleep(for: Self.keystrokeInterval * 3)
                let busyTime = mainThreadTime - busyStart
                let readStart = Self.clock.now
                _ = try await ledger.object.fetchOrders()
                let readTime = readStart.duration(to: Self.clock.now)
                // 第一次是暖機
                if round > 0 {
                    result.updateTimes.append(updateTime)
                    result.busyTimes.append(busyTime)
                    result.readTimes.append(readTime)
                }
            }

            // Then
            try record("客戶頁更新", result)
            hide(window)
            XCTAssertEqual(handle.close(), [])
        }
    }
}

// MARK: - Nested Types

private extension SharedStoreHostPerformanceTests {

    /// 逐字輸入的量測結果
    struct TypingResult {

        /// 每次按鍵從送出到返回的時間，不含暖機
        var sends: [Duration] = []

        /// 每次按鍵到下一次按鍵之間，主執行緒實際執行的時間，不含暖機
        var busyTimes: [Duration] = []

        /// 每次按鍵之後畫面值的筆數，包含暖機
        var rowCounts: [Int] = []

        /// 建立宿主之後對映的次數，包含暖機
        var mappingCount = 0
    }

    /// 邊輸入邊重建的量測結果
    struct RebuildResult {

        /// 每次按鍵從送出到返回的時間，這時背景正在重建
        var sends: [Duration] = []

        /// 每次重建期間記憶體用量增加的最大值，單位是位元組
        var peakBytes: [Int] = []

        /// 每次重建並回收後，記憶體用量比第一次重建之前增加的量，單位是位元組
        var settledBytes: [Int] = []

        /// 每次重建之後畫面值的筆數
        var rowCounts: [Int] = []
    }

    /// 逐字輸入印出的內容
    struct TypingReport: Encodable {

        /// 量測的項目
        let label: String

        /// 清單的筆數
        let rowCount: Int

        /// 計入統計的按鍵次數
        let keystrokeCount: Int

        /// 對映的次數，包含暖機
        let mappingCount: Int

        /// 送出時間的第 95 百分位，單位是毫秒
        let sendP95: Double

        /// 送出時間的最大值，單位是毫秒
        let sendMax: Double

        /// 主執行緒執行時間的第 95 百分位，單位是毫秒
        let busyP95: Double

        /// 主執行緒執行時間的最大值，單位是毫秒
        let busyMax: Double
    }

    /// 邊輸入邊重建印出的內容
    struct RebuildReport: Encodable {

        /// 量測的項目
        let label: String

        /// 清單的筆數
        let rowCount: Int

        /// 送出時間的第 95 百分位，單位是毫秒
        let sendP95: Double

        /// 每次重建期間記憶體用量增加的最大值，單位是 KB
        let peakKilobytes: [Int]

        /// 每次重建並回收後，記憶體用量比第一次重建之前增加的量，單位是 KB
        let settledKilobytes: [Int]
    }

    /// 客戶頁在寫入一筆訂單後更新的量測結果
    struct CustomersUpdateResult {

        /// 寫入完成到畫面的值更新的時間，包含重新讀取全部訂單
        var updateTimes: [Duration] = []

        /// 寫入完成到畫面更新後，主執行緒實際執行的時間
        var busyTimes: [Duration] = []

        /// 單獨讀取全部訂單的時間
        var readTimes: [Duration] = []
    }

    /// 客戶頁第一份內容印出的內容
    struct FirstContentReport: Encodable {

        /// 量測的項目
        let label: String

        /// 訂單的數量
        let orderCount: Int

        /// 等待時間的第 95 百分位，單位是毫秒
        let p95: Double

        /// 等待時間的最大值，單位是毫秒
        let max: Double
    }

    /// 客戶頁更新印出的內容
    struct CustomersUpdateReport: Encodable {

        /// 量測的項目
        let label: String

        /// 開始時訂單的數量
        let orderCount: Int

        /// 更新時間的中位數，單位是毫秒
        let updateMedian: Double

        /// 更新時間的第 95 百分位，單位是毫秒
        let updateP95: Double

        /// 主執行緒執行時間的中位數，單位是毫秒
        let busyMedian: Double

        /// 主執行緒執行時間的第 95 百分位，單位是毫秒
        let busyP95: Double

        /// 讀取時間的中位數，單位是毫秒
        let readMedian: Double
    }

    /// 計算對映次數的包裝，對映交給畫面使用的實作
    @MainActor
    final class CountingMapping {

        /// 對映的次數
        private(set) var count = 0

        /// 畫面使用的實作
        private let base = SyntheticOrderListMapping(
            reader: SharedFieldReader(screenName: "測試清單", record: { XCTFail($0) })
        )

        /// 每次對映的狀態是第幾次建立的列
        private let generations: AsyncStream<Int32>

        /// 送出 `generations` 的物件
        private let continuation: AsyncStream<Int32>.Continuation

        /// 建立還沒有對映過的包裝
        init() {
            (generations, continuation) = AsyncStream.makeStream()
        }

        /// 對映一個狀態並計入次數
        ///
        /// - Parameter state: 共用模組目前的狀態
        /// - Returns: 畫面要顯示的值
        func makeViewState(
            from state: SyntheticOrderListState
        ) -> SyntheticOrderListViewState {
            count += 1
            defer { continuation.yield(state.generation) }
            return base.makeViewState(from: state)
        }

        /// 等到宿主對映過指定次數建立的列
        ///
        /// - Parameter generation: 第幾次建立的列
        func waitForGeneration(_ generation: Int32) async {
            for await mapped in generations where mapped >= generation {
                return
            }
        }
    }
}

// MARK: - Computed Properties

private extension SharedStoreHostPerformanceTests {

    /// 送出時間第 95 百分位的上限；實機是 60 Hz 的一格，模擬器比實機快，取一半
    var sendThreshold: Duration {
        #if targetEnvironment(simulator)
        return .milliseconds(8)
        #else
        return .milliseconds(16)
        #endif
    }

    /// 主執行緒到目前為止實際執行的時間，不含等待
    var mainThreadTime: Duration {
        .nanoseconds(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID))
    }
}

// MARK: - Private Method

private extension SharedStoreHostPerformanceTests {

    /// 逐字輸入搜尋文字再逐字刪除，重複 `roundCount` 輪
    ///
    /// - Parameter rowCount: 清單的筆數
    /// - Returns: 每次按鍵的量測結果
    /// - Throws: 建立 Store 或顯示畫面失敗時丟出錯誤
    func typeQuery(rowCount: Int32) async throws -> TypingResult {
        try await SyntheticOrderListTestSupport.withStore(rowCount: rowCount) { facade in
            let countingMapping = CountingMapping()
            let handle = SyntheticOrderListHandle(
                source: SharedStoreSource(
                    facade: facade,
                    makeViewState: { countingMapping.makeViewState(from: $0) }
                )
            )
            let window = try await ViewLayoutMeasurementSupport.show(
                SyntheticOrderListScreen(handle: handle)
            )
            defer {
                window.isHidden = true
                window.rootViewController = nil
            }
            // 第一次對映在建立宿主時完成，不計入按鍵的次數
            let initialCount = countingMapping.count
            let lengths = Array(1...Self.query.count) + (0..<Self.query.count).reversed()
            var result = TypingResult()
            for round in 0..<Self.roundCount {
                for length in lengths {
                    let intent = SyntheticOrderListIntent.SearchTextChanged(
                        text: String(Self.query.prefix(length))
                    )
                    let busyStart = mainThreadTime
                    let start = Self.clock.now
                    handle.host.send(intent)
                    let sendTime = start.duration(to: Self.clock.now)
                    result.rowCounts.append(handle.host.viewState.rowCount)
                    try await Self.clock.sleep(until: start + Self.keystrokeInterval)
                    let busyTime = mainThreadTime - busyStart
                    // 第一輪是暖機
                    if round > 0 {
                        result.sends.append(sendTime)
                        result.busyTimes.append(busyTime)
                    }
                }
            }
            result.mappingCount = countingMapping.count - initialCount
            return result
        }
    }

    /// 每次按鍵的同時在背景重建全部的列，重複 `rebuildCount` 次
    ///
    /// 輸入的文字都符合全部的列，每次重建後畫面值的大小相同，記憶體用量才能互相比較
    ///
    /// - Parameter rowCount: 清單的筆數
    /// - Returns: 每次重建的量測結果
    /// - Throws: 建立 Store 或顯示畫面失敗時丟出錯誤
    func typeWhileRebuilding(rowCount: Int32) async throws -> RebuildResult {
        try await SyntheticOrderListTestSupport.withStore(rowCount: rowCount) { facade in
            let countingMapping = CountingMapping()
            let handle = SyntheticOrderListHandle(
                source: SharedStoreSource(
                    facade: facade,
                    makeViewState: { countingMapping.makeViewState(from: $0) }
                )
            )
            let window = try await ViewLayoutMeasurementSupport.show(
                SyntheticOrderListScreen(handle: handle)
            )
            defer {
                window.isHidden = true
                window.rootViewController = nil
            }
            // 先畫完第一次的畫面，它用掉的記憶體不算在重建
            try await Self.clock.sleep(for: Self.keystrokeInterval)
            makeLifetimeProbe().collectGarbage()
            let baseline = MemoryFootprintSampler.currentFootprint
            var result = RebuildResult()
            for index in 0..<Self.rebuildCount {
                let text = String(Self.query.prefix(index % 2 + 1))
                let footprint = MemoryFootprintSampler()
                handle.host.send(SyntheticOrderListIntent.RebuildRequested.shared)
                let start = Self.clock.now
                handle.host.send(SyntheticOrderListIntent.SearchTextChanged(text: text))
                result.sends.append(start.duration(to: Self.clock.now))
                // 列在建立 Store 時已經建立過一次
                await countingMapping.waitForGeneration(Int32(index + 2))
                result.rowCounts.append(handle.host.viewState.rowCount)
                // 讓主執行緒畫完並放開暫時的物件，回收後留下的才是真的還被持有的
                try await Self.clock.sleep(for: Self.keystrokeInterval)
                result.peakBytes.append(await footprint.stop())
                makeLifetimeProbe().collectGarbage()
                result.settledBytes.append(MemoryFootprintSampler.currentFootprint - baseline)
            }
            return result
        }
    }

    /// 建立放好 500 筆訂單的共用資料庫後執行量測，結束時關閉並刪除
    ///
    /// - Parameter body: 使用共用物件與訂單服務的量測
    /// - Throws: 建立資料庫、寫入訂單、`body` 或刪除目錄失敗時丟出錯誤
    func withCustomersLedger(
        _ body: @escaping @MainActor (
            KotlinReference<SharedEnvironment>,
            OrderService
        ) async throws -> Void
    ) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor [self] environment in
            let service = SharedOrderAdapter(environment: environment, makeUUID: { UUID() }).service
            for index in 0..<Self.orderCount {
                try await service.createOrder(makeCustomerOrder(at: index))
            }
            try await body(environment, service)
        }
    }

    /// 建立客戶輪流出現的訂單，每筆有三項商品與兩項費用
    ///
    /// - Parameter index: 訂單的順序
    /// - Returns: 訂單
    func makeCustomerOrder(at index: Int) -> LedgerOrder {
        .fixture(
            id: String(format: "A%04d", index),
            customer: LedgerCustomer(
                name: "客戶 \(index % Self.customerCount)",
                initials: "客戶",
                tier: .regular
            ),
            status: .delivered,
            currency: .jpy,
            date: Date(timeIntervalSince1970: 1_700_000_000 - Double(index) * 40_000),
            items: (0..<3).map { itemIndex in
                LedgerOrderItem(
                    id: UUID(),
                    name: "商品 \(index)-\(itemIndex)",
                    quantity: itemIndex + 1,
                    unitPrice: Decimal(1_280 + index)
                )
            },
            itemCost: Decimal(7_680 + index * 6),
            domesticShipping: 60,
            internationalShipping: 320,
            foreignDomesticShipping: 550,
            chargedAmount: Decimal(9_800 + index * 7),
            orderSource: "",
            paymentMethod: "",
            feeEntries: (0..<2).map { feeIndex in
                OrderFeeEntry(
                    name: "費用 \(feeIndex)",
                    calculation: .rate,
                    rateBase: .chargedAmount,
                    rounding: .unrounded,
                    value: Decimal(string: "0.0275") ?? 0,
                    origin: .other
                )
            }
        )
    }

    /// 在視窗顯示客戶頁
    ///
    /// - Parameter handle: 客戶頁的 Store
    /// - Returns: 顯示客戶頁的視窗
    /// - Throws: 沒有可用的視窗場景時丟出錯誤
    func showCustomers(_ handle: CustomersStoreFactory.Handle) async throws -> UIWindow {
        try await ViewLayoutMeasurementSupport.show(
            SharedStoreContainerView(handle: handle, onOutput: { _ in }) { host, send in
                CustomersView(viewState: host.viewState, send: send)
            }
        )
    }

    /// 移除視窗的內容
    ///
    /// - Parameter window: 要移除內容的視窗
    func hide(_ window: UIWindow) {
        window.isHidden = true
        window.rootViewController = nil
    }

    /// 等到客戶頁的內容符合條件
    ///
    /// - Parameters:
    ///   - host: 客戶頁的宿主
    ///   - isExpected: 客戶列是否已經是要等的內容
    /// - Returns: 符合條件的客戶列；宿主提早結束時是空清單
    func waitForCustomers(
        in host: SharedStoreHost<
            CustomersViewState,
            any SharedPresentation.customers.CustomersIntent,
            CustomersViewOutput
        >,
        _ isExpected: ([CustomerSummary]) -> Bool
    ) async -> [CustomerSummary] {
        for await viewState in Observations({ host.viewState }) {
            if case .loaded(let customers) = viewState.content, isExpected(customers) {
                return customers
            }
        }
        return []
    }

    /// 每次按鍵之後預期的筆數；每一輪只有輸入完整的搜尋文字時會篩掉列
    ///
    /// - Parameters:
    ///   - total: 清單的筆數
    ///   - matching: 符合完整搜尋文字的筆數
    /// - Returns: 依按鍵順序的筆數
    func expectedRowCounts(total: Int, matching: Int) -> [Int] {
        (0..<100).map { $0 % 20 == 9 ? matching : total }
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

    /// 把逐字輸入的結果印到測試紀錄
    ///
    /// - Parameters:
    ///   - label: 量測的項目
    ///   - rowCount: 清單的筆數
    ///   - result: 量測的結果
    /// - Throws: 結果不能寫成 JSON 時丟出錯誤
    func record(_ label: String, rowCount: Int, _ result: TypingResult) throws {
        try printReport(
            TypingReport(
                label: label,
                rowCount: rowCount,
                keystrokeCount: result.sends.count,
                mappingCount: result.mappingCount,
                sendP95: milliseconds(percentile95(result.sends)),
                sendMax: milliseconds(result.sends.max() ?? .zero),
                busyP95: milliseconds(percentile95(result.busyTimes)),
                busyMax: milliseconds(result.busyTimes.max() ?? .zero)
            )
        )
    }

    /// 把邊輸入邊重建的結果印到測試紀錄
    ///
    /// - Parameters:
    ///   - label: 量測的項目
    ///   - rowCount: 清單的筆數
    ///   - result: 量測的結果
    /// - Throws: 結果不能寫成 JSON 時丟出錯誤
    func record(_ label: String, rowCount: Int, _ result: RebuildResult) throws {
        try printReport(
            RebuildReport(
                label: label,
                rowCount: rowCount,
                sendP95: milliseconds(percentile95(result.sends)),
                peakKilobytes: result.peakBytes.map { $0 / 1_024 },
                settledKilobytes: result.settledBytes.map { $0 / 1_024 }
            )
        )
    }

    /// 把客戶頁更新的結果印到測試紀錄
    ///
    /// - Parameters:
    ///   - label: 量測的項目
    ///   - result: 量測的結果
    /// - Throws: 結果不能寫成 JSON 時丟出錯誤
    func record(_ label: String, _ result: CustomersUpdateResult) throws {
        try printReport(
            CustomersUpdateReport(
                label: label,
                orderCount: Self.orderCount,
                updateMedian: milliseconds(median(result.updateTimes)),
                updateP95: milliseconds(percentile95(result.updateTimes)),
                busyMedian: milliseconds(median(result.busyTimes)),
                busyP95: milliseconds(percentile95(result.busyTimes)),
                readMedian: milliseconds(median(result.readTimes))
            )
        )
    }

    /// 印出一行 JSON
    ///
    /// - Parameter report: 要印出的內容
    /// - Throws: 內容不能寫成 JSON 時丟出錯誤
    func printReport(_ report: some Encodable) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(report)
        print("[Performance] \(String(decoding: data, as: UTF8.self))")
    }
}
