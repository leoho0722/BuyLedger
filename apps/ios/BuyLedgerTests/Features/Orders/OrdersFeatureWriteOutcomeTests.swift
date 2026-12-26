//
//  OrdersFeatureWriteOutcomeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersFeature.State` 的單元測試，涵蓋訂單寫入結果對詳情與通知的影響
struct OrdersFeatureWriteOutcomeTests {

    /// 驗證新增訂單存檔後不自動開啟詳情或顯示通知
    @Test
    func writeOutcome_新增訂單存檔_不自動開啟詳情() {
        // Given
        let state = OrdersFeatureTestSupport.makeState(orders: [
            LedgerOrder.fixture(id: "A"),
            LedgerOrder.fixture(id: "N"),
        ])

        // When
        let outcome = state.writeOutcome(for: .saved(id: "N", isNewOrder: true))

        // Then
        #expect(outcome.detailPopIDs.isEmpty)
        #expect(!outcome.shouldPopUnavailableDetails)
        #expect(outcome.closesEditOf == nil)
        #expect(outcome.notice == nil)
    }

    /// 驗證新增訂單存檔時，保留既有詳情路徑
    @Test
    func writeOutcome_新增訂單存檔_保留既有詳情path() {
        // Given
        var state = OrdersFeatureTestSupport.makeState(orders: [LedgerOrder.fixture(id: "N")])
        state.detail.showDetail(orderID: "N")
        let pathIDsBefore = Array(state.detail.path.ids)

        // When
        let outcome = state.writeOutcome(for: .saved(id: "N", isNewOrder: true))

        // Then
        #expect(outcome.detailPopIDs.isEmpty)
        #expect(Array(state.detail.path.ids) == pathIDsBefore)
    }

    /// 驗證編輯既有訂單儲存後，保留目前詳情路徑
    @Test
    func writeOutcome_編輯既有訂單_保留目前詳情path() {
        // Given
        var state = OrdersFeatureTestSupport.makeState(orders: [
            LedgerOrder.fixture(id: "A"),
            LedgerOrder.fixture(id: "B"),
        ])
        state.detail.showDetail(orderID: "B")
        let pathIDsBefore = Array(state.detail.path.ids)

        // When
        let outcome = state.writeOutcome(for: .saved(id: "A", isNewOrder: false))

        // Then
        #expect(outcome.detailPopIDs.isEmpty)
        #expect(Array(state.detail.path.ids) == pathIDsBefore)
    }

    /// 驗證合併完成後只標記來源訂單詳情移除
    @Test
    func writeOutcome_合併完成_標記來源詳情移除() {
        // Given
        let state = OrdersFeatureTestSupport.makeState(orders: [
            LedgerOrder.fixture(id: "M", mergedSourceIDs: ["A", "B"]),
            LedgerOrder.fixture(id: "C"),
        ])

        // When
        let outcome = state.writeOutcome(for: .merged(id: "M"))

        // Then
        #expect(outcome.detailPopIDs == ["A", "B"])
    }

    /// 驗證合併結果已有詳情路徑時，只標記合併來源移除
    @Test
    func writeOutcome_合併結果已有詳情path_標記來源詳情移除() {
        // Given
        var state = OrdersFeatureTestSupport.makeState(orders: [
            LedgerOrder.fixture(id: "M", mergedSourceIDs: ["A", "B"]),
        ])
        state.detail.showDetail(orderID: "M")

        // When
        let outcome = state.writeOutcome(for: .merged(id: "M"))

        // Then
        #expect(outcome.detailPopIDs == ["A", "B"])
    }

    /// 驗證刪除訂單後，要求移除詳情並關閉該訂單表單
    @Test
    func writeOutcome_刪除訂單_移除詳情並關閉表單() {
        // Given
        let state = OrdersFeatureTestSupport.makeState(orders: [
            LedgerOrder.fixture(id: "B"),
            LedgerOrder.fixture(id: "C"),
        ])

        // When
        let outcome = state.writeOutcome(for: .deleted("A"))

        // Then
        #expect(outcome.detailPopIDs == ["A"])
        #expect(outcome.closesEditOf == "A")
    }

    /// 驗證寫入失敗時，依失敗原因決定是否移除已不存在的詳情，並以一次性通知顯示對應訊息
    ///
    /// - Parameter scenario: 寫入失敗案例，含失敗原因、是否移除詳情與通知訊息
    @Test(arguments: WriteFailureCase.allCases)
    func writeOutcome_寫入失敗_依原因決定是否移除詳情並顯示通知(scenario: WriteFailureCase) {
        // Given
        let state = OrdersFeatureTestSupport.makeState(orders: [LedgerOrder.fixture(id: "A")])

        // When
        let outcome = state.writeOutcome(for: .failed(scenario.failure))

        // Then
        let expected = OrdersPresentationFeatureTestSupport.failureNotice(scenario.message)
        #expect(outcome.shouldPopUnavailableDetails == scenario.shouldPopUnavailableDetails)
        #expect(outcome.notice == expected)
    }
}

// MARK: - Nested Types

extension OrdersFeatureWriteOutcomeTests {

    /// 寫入失敗的測試案例，對應失敗原因、是否移除已不存在的詳情與通知訊息
    struct WriteFailureCase: Sendable {

        /// 合併失敗與內容衝突要移除詳情、刪除失敗不移除的案例
        static let allCases = [
            Self(
                failure: .merge,
                shouldPopUnavailableDetails: true,
                message: "orders.general.message.mergedOrderSaved"
            ),
            Self(
                failure: .delete,
                shouldPopUnavailableDetails: false,
                message: "orders.general.message.orderDeletedTry"
            ),
            Self(
                failure: .conflict(isDeleted: false),
                shouldPopUnavailableDetails: true,
                message: "orders.general.message.orderChangedElsewhere"
            ),
            Self(
                failure: .conflict(isDeleted: true),
                shouldPopUnavailableDetails: true,
                message: "orders.general.message.orderNoLongerExists"
            ),
        ]

        /// 寫入操作回報的失敗原因
        let failure: OrderWriteOperations.Failure

        /// 是否要求移除已不存在的訂單詳情
        let shouldPopUnavailableDetails: Bool

        /// 通知內容的本地化訊息
        let message: LocalizedStringResource
    }
}
