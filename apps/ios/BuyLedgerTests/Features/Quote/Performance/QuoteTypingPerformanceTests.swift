//
//  QuoteTypingPerformanceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Darwin
import SwiftUI
import UIKit
import XCTest

@testable import BuyLedger

/// 報價頁連續輸入金額與目標毛利的效能測試
///
/// - Note: 門檻只適用最佳化建置，執行方式見 `apps/ios/README.md`
@MainActor
final class QuoteTypingPerformanceTests: XCTestCase {

    // MARK: - Properties

    /// 計時用的時鐘，不受系統時間調整影響
    private static let clock = ContinuousClock()

    /// 相鄰兩次按鍵的間隔
    private static let keystrokeInterval = Duration.milliseconds(100)

    /// 每一輪逐字輸入的商品定價，刪除時反過來
    private static let itemPrices: [Decimal] = [1, 12, 128, 1_280, 12_800]

    /// 每一輪在定價輸入完後逐字輸入再刪除的目標毛利
    private static let targetMargins: [Decimal] = [3, 30, 3, 0]

    /// 輸入的輪數，第一輪是暖機，不計入統計
    private static let roundCount = 6

    /// 每按一鍵主執行緒執行時間的上限，超過時使用者會覺得輸入變慢
    private static let busyThreshold = Duration.milliseconds(100)

    /// 驗證報價頁連續輸入金額與目標毛利時，每按一鍵主執行緒執行的時間不超過門檻
    ///
    /// - Throws: 建立資料庫、顯示畫面或寫出結果失敗時丟出錯誤
    func testSend_連續輸入金額與目標毛利_主執行緒執行時間不超過門檻() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor [self] environment in
            // Given
            let handle = QuoteStoreFactory(environment: environment).make()
            // 新台幣不用等匯率，每次輸入都會重算建議售價與成本拆解
            handle.host.send(SharedPresentation.quote.QuoteIntent.CurrencySelected(code: "TWD"))
            let window = try await ViewLayoutMeasurementSupport.show(
                NavigationStack {
                    QuoteView(host: handle.host, send: { handle.host.send($0) })
                }
            )
            try await Self.clock.sleep(for: Self.keystrokeInterval * 5)
            var busyTimes: [Duration] = []

            // When
            for round in 0..<Self.roundCount {
                for (field, value) in keystrokes {
                    let previousPrice = handle.host.viewState.suggestedTWD
                    let busyStart = mainThreadTime
                    let start = Self.clock.now
                    handle.host.send(field.changeIntent(value: value))
                    XCTAssertEqual(handle.host.viewState.value(of: field), value)
                    // 建議售價沒有改變時，量到的不是重算的時間
                    XCTAssertNotNil(handle.host.viewState.suggestedTWD)
                    XCTAssertNotEqual(handle.host.viewState.suggestedTWD, previousPrice)
                    try await Self.clock.sleep(until: start + Self.keystrokeInterval)
                    let busyTime = mainThreadTime - busyStart
                    // 第一輪是暖機
                    if round > 0 {
                        busyTimes.append(busyTime)
                    }
                }
            }

            // Then
            window.isHidden = true
            window.rootViewController = nil
            XCTAssertTrue(handle.close().isEmpty)
            try record(busyTimes)
            XCTAssertLessThanOrEqual(percentile95(busyTimes), Self.busyThreshold)
        }
    }
}

// MARK: - Nested Types

private extension QuoteTypingPerformanceTests {

    /// 連續輸入印出的內容
    struct TypingReport: Encodable {

        /// 量測的項目
        let label: String

        /// 計入統計的按鍵次數
        let keystrokeCount: Int

        /// 主執行緒執行時間的中位數，單位是毫秒
        let busyMedian: Double

        /// 主執行緒執行時間的第 95 百分位，單位是毫秒
        let busyP95: Double

        /// 主執行緒執行時間的最大值，單位是毫秒
        let busyMax: Double
    }
}

// MARK: - Computed Properties

private extension QuoteTypingPerformanceTests {

    /// 每一輪依序按的鍵：輸入定價、輸入並刪除目標毛利、刪除定價
    var keystrokes: [(field: QuoteViewState.FocusedField, value: Decimal)] {
        Self.itemPrices.map { (.itemPrice, $0) }
            + Self.targetMargins.map { (.targetMarginPercent, $0) }
            + Self.itemPrices.dropLast().reversed().map { (.itemPrice, $0) }
            + [(.itemPrice, 0)]
    }

    /// 主執行緒到目前為止實際執行的時間，不含等待
    var mainThreadTime: Duration {
        .nanoseconds(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID))
    }
}

// MARK: - Private Method

private extension QuoteTypingPerformanceTests {

    /// 取第 95 百分位，也就是至少 95% 的值不超過它
    ///
    /// - Parameter values: 至少一個值
    /// - Returns: 第 95 百分位
    func percentile95(_ values: [Duration]) -> Duration {
        values.sorted()[(values.count * 95 + 99) / 100 - 1]
    }

    /// 換算成毫秒，留三位小數
    ///
    /// - Parameter duration: 要換算的時間
    /// - Returns: 毫秒
    func milliseconds(_ duration: Duration) -> Double {
        (duration / .microseconds(1)).rounded() / 1_000
    }

    /// 把結果印到測試紀錄
    ///
    /// - Parameter busyTimes: 每按一鍵主執行緒執行的時間
    /// - Throws: 結果不能寫成 JSON 時丟出錯誤
    func record(_ busyTimes: [Duration]) throws {
        let report = TypingReport(
            label: "報價連續輸入",
            keystrokeCount: busyTimes.count,
            busyMedian: milliseconds(busyTimes.sorted()[(busyTimes.count - 1) / 2]),
            busyP95: milliseconds(percentile95(busyTimes)),
            busyMax: milliseconds(busyTimes.max() ?? .zero)
        )
        let data = try JSONEncoder().encode(report)
        print("[Performance] \(String(decoding: data, as: UTF8.self))")
    }
}
