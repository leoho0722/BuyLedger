//
//  SharedLedgerPerformanceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import SwiftData
import XCTest

@testable import BuyLedger

/// 第一次啟動時匯入、比對與切換的效能測試，資料是 1,000 筆訂單與 960 張照片
///
/// - Note: 門檻只適用最佳化建置，執行方式見 `apps/ios/README.md`
final class SharedLedgerPerformanceTests: XCTestCase {

    // MARK: - Properties

    /// 計時用的時鐘，不受系統時間調整影響
    private static let clock = ContinuousClock()

    /// 切換到共用資料庫的耗時上限
    private static let switchThreshold = Duration.seconds(30)

    /// 訂單的數量
    private static let orderCount = 1_000

    /// 有照片的訂單數量，每筆 5 張
    private static let photographedOrderCount = 192

    /// 驗證還沒匯入的裝置第一次啟動時，匯入、比對與切換在 30 秒內完成
    ///
    /// - Throws: 建立裝置或刪除目錄失敗時丟出錯誤
    func testSwitch_千筆訂單與照片_三十秒內完成() async throws {
        // Given
        let device = try makeDevice()

        // When
        let footprint = MemoryFootprintSampler()
        let start = Self.clock.now
        let launch = await device.launch()
        let elapsed = start.duration(to: Self.clock.now)

        // Then
        let peak = await footprint.stop()
        XCTAssertEqual(launch.status.mode, .sharedPrimary)
        print("[Performance] 切換：\(elapsed)，記憶體增加 \(peak / 1_048_576) MB")
        XCTAssertLessThanOrEqual(elapsed, Self.switchThreshold)
        try await launch.terminate()
        try device.remove()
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
}
