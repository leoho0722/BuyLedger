//
//  SharedLedgerPerformanceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import SwiftData
import XCTest

@testable import BuyLedger

/// 以共用資料庫為主時整批讀取、切換與對齊的效能測試，資料是 1,000 筆訂單與 960 張照片
///
/// - Note: 門檻只適用最佳化建置，執行方式見 `apps/ios/README.md`
final class SharedLedgerPerformanceTests: XCTestCase {

    // MARK: - Properties

    /// 計時用的時鐘，不受系統時間調整影響
    private static let clock = ContinuousClock()

    /// 切換到共用資料庫的耗時上限
    private static let switchThreshold = Duration.seconds(30)

    /// 進入主內容之後，一筆寫入要等比對或對齊的時間上限
    private static let writeWaitThreshold = Duration.seconds(1)

    /// 訂單的數量
    private static let orderCount = 1_000

    /// 有照片的訂單數量，每筆 5 張
    private static let photographedOrderCount = 192

    /// 驗證連續 5 次整批讀取全部訂單，從共用資料庫讀取的耗時不超過 SwiftData 的兩倍
    ///
    /// - Throws: 建立裝置、讀取訂單或刪除目錄失敗時丟出錯誤
    func testFetchOrders_千筆訂單_耗時不超過SwiftData兩倍() async throws {
        // Given
        let device = try makeDevice()
        let launch = await device.launchSharedBuild()
        XCTAssertEqual(launch.status.mode, .sharedPrimary)
        let legacyOrders = OrderService.swiftData(database: device.makeDatabase())
        let sharedOrders = launch.makeOrderService(for: device.makeDatabase())
        // 第一次讀取包含開啟資料庫與載入程式碼的時間，不列入比較
        let legacyCount = try await legacyOrders.fetchOrders().count
        let sharedCount = try await sharedOrders.fetchOrders().count

        // When
        let legacy = try await measure { try await legacyOrders.fetchOrders() }
        let shared = try await measure { try await sharedOrders.fetchOrders() }

        // Then
        XCTAssertEqual(legacyCount, Self.orderCount)
        XCTAssertEqual(sharedCount, Self.orderCount)
        record("fetchOrders SwiftData", legacy)
        record("fetchOrders 共用資料庫", shared)
        XCTAssertLessThanOrEqual(shared.elapsed, legacy.elapsed * 2)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證第一次啟動以共用資料庫為主的版本時，匯入、比對與切換在 30 秒內完成
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    func testSwitch_千筆訂單與照片_三十秒內完成() async throws {
        // Given
        let device = try makeDevice()

        // When
        let footprint = MemoryFootprintSampler()
        let start = Self.clock.now
        let launch = await device.launchSharedBuild()
        let elapsed = start.duration(to: Self.clock.now)

        // Then
        let peak = await footprint.stop()
        XCTAssertEqual(launch.status.mode, .sharedPrimary)
        record("切換", Measurement(elapsed: elapsed, peakBytes: peak))
        XCTAssertLessThanOrEqual(elapsed, Self.switchThreshold)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證進入主內容之後的每日比對進行時，寫入最多等 1 秒
    ///
    /// - Throws: 建立裝置、讀取狀態或刪除目錄失敗時丟出錯誤
    func testDailyComparison_兩邊相同_寫入等待不超過一秒() async throws {
        // Given
        let device = try makeDevice()
        try await device.launchSharedBuild().terminate()
        let launch = await device.launchSharedBuildNextDay()

        // When
        let waits = LedgerWriterWaitSampler(writer(of: launch))
        let start = Self.clock.now
        let mode = await launch.perform(.compareStoresDaily)
        let elapsed = start.duration(to: Self.clock.now)

        // Then
        let longestWait = await waits.stop()
        XCTAssertEqual(mode, .sharedPrimary)
        let lastAlignment = try await launch.sharedStatus().lastAlignment
        XCTAssertNil(lastAlignment)
        print("[Performance] 每日比對：\(elapsed)，寫入最久等待 \(longestWait)")
        XCTAssertLessThanOrEqual(longestWait, Self.writeWaitThreshold)
        try await launch.terminate()
        try device.remove()
    }

    /// 記錄全部訂單都不同時，把共用資料庫的資料更新到 SwiftData 的時間與記憶體高峰，並驗證更新後兩邊相同、寫入最多等 1 秒
    ///
    /// - Throws: 建立裝置、改動共用資料庫或刪除目錄失敗時丟出錯誤
    func testAlignment_全部訂單都不同_更新後兩邊相同() async throws {
        // Given
        let device = try makeDevice()
        try await device.launchSharedBuild().terminate()
        try device.changeSharedOrders()
        let launch = await device.launchSharedBuildNextDay()

        // When
        let footprint = MemoryFootprintSampler()
        let waits = LedgerWriterWaitSampler(writer(of: launch))
        let start = Self.clock.now
        let mode = await launch.perform(.compareStoresDaily)
        let elapsed = start.duration(to: Self.clock.now)

        // Then
        let peak = await footprint.stop()
        let longestWait = await waits.stop()
        XCTAssertEqual(mode, .sharedPrimary)
        let updatedCount = try await launch.sharedStatus().lastAlignment?.counts.updatedCount
        XCTAssertEqual(updatedCount, Self.orderCount)
        record("對齊", Measurement(elapsed: elapsed, peakBytes: peak))
        print("[Performance] 對齊期間寫入最久等待 \(longestWait)")
        XCTAssertLessThanOrEqual(longestWait, Self.writeWaitThreshold)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Nested Types

private extension SharedLedgerPerformanceTests {

    /// 一次量測的結果
    struct Measurement {

        /// 花費的時間
        let elapsed: Duration

        /// 量測期間記憶體用量比開始時增加的最大值，單位是位元組
        let peakBytes: Int
    }
}

// MARK: - Private Method

private extension SharedLedgerPerformanceTests {

    /// 建立已經放好訂單與照片的裝置
    ///
    /// - Returns: 還沒匯入過的裝置
    /// - Throws: 建立目錄、資料庫或寫入失敗時丟出錯誤
    func makeDevice() throws -> MigrationTestDevice {
        try MigrationTestDevice(
            inserting: (0..<Self.orderCount).map { OrderRecord(order: makeOrder(at: $0)) }
        )
    }

    /// 取出一次啟動的寫入器
    ///
    /// - Parameter launch: 已經開啟共用資料庫的啟動
    /// - Returns: 共用模組唯一的寫入器
    func writer(of launch: MigrationTestLaunch) -> KotlinReference<SharedData.LedgerWriter> {
        KotlinReference(launch.operations.ledger.environment.object.ledgerWriter())
    }

    /// 建立欄位與筆數接近日常記帳的訂單
    ///
    /// - Parameter index: 訂單的順序
    /// - Returns: 訂單
    func makeOrder(at index: Int) -> LedgerOrder {
        let photoCount = index < Self.photographedOrderCount ? 5 : 0
        return .fixture(
            id: String(format: "A%04d", index),
            customer: LedgerCustomer(name: "客戶 \(index % 120)", initials: "AM", tier: .regular),
            status: .delivered,
            currency: .jpy,
            date: MigrationTestDevice.launchTime.addingTimeInterval(Double(-index) * 40_000),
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
            notes: "第 \(index) 筆的備註",
            photos: (0..<photoCount).map { makePhoto(seed: index * 5 + $0) },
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

    /// 建立內容彼此不同的照片，大小和壓縮過的照片相近
    ///
    /// - Parameter seed: 決定內容的數字
    /// - Returns: 300 KB 的資料
    func makePhoto(seed: Int) -> Data {
        var state = UInt64(seed + 1)
        var photo = Data(capacity: 300_000)
        while photo.count < 300_000 {
            // 線性同餘法，每次執行的內容相同
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            withUnsafeBytes(of: state) { photo.append(contentsOf: $0) }
        }
        return photo
    }

    /// 量測連續 5 次讀取的時間與記憶體
    ///
    /// - Parameter fetchOrders: 讀取全部訂單
    /// - Returns: 量測的結果
    /// - Throws: 讀取的錯誤
    func measure(
        _ fetchOrders: () async throws -> [LedgerOrder]
    ) async throws -> Measurement {
        let footprint = MemoryFootprintSampler()
        let start = Self.clock.now
        for _ in 0..<5 {
            _ = try await fetchOrders()
        }
        let elapsed = start.duration(to: Self.clock.now)
        return Measurement(elapsed: elapsed, peakBytes: await footprint.stop())
    }

    /// 把量測的結果印到測試紀錄
    ///
    /// - Parameters:
    ///   - label: 量測的項目
    ///   - measurement: 量測的結果
    func record(_ label: String, _ measurement: Measurement) {
        let megabytes = measurement.peakBytes / 1_048_576
        print("[Performance] \(label)：\(measurement.elapsed)，記憶體增加 \(megabytes) MB")
    }
}
