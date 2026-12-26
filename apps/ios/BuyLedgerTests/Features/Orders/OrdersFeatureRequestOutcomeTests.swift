//
//  OrdersFeatureRequestOutcomeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersFeature.State` 的單元測試，涵蓋請求前置條件、寫入請求的產生，以及 AI 摘要在多類別篩選下的明細與範圍
struct OrdersFeatureRequestOutcomeTests {

    /// 驗證請求的訂單不存在時，`requestOutcome` 回傳 `.none`，不套用任何變更
    @Test
    func requestOutcome_請求的訂單不存在_回傳none() {
        // Given
        let state = OrdersFeatureTestSupport.makeState(orders: [LedgerOrder.fixture(id: "A")])
        let context = OrderDateContext(
            now: OrdersFeatureTestSupport.now,
            calendar: TestEnvironment.fixedCalendar()
        )

        // When
        let outcome = state.requestOutcome(for: .edit("missing"), context: context, formID: UUID(1))

        // Then
        #expect(isNone(outcome))
    }

    /// 驗證編輯既有訂單缺少表單識別值時，`requestOutcome` 回傳 `.none`，不呈現表單
    @Test
    func requestOutcome_編輯既有訂單缺少表單識別值_回傳none() {
        // Given
        let state = OrdersFeatureTestSupport.makeState(orders: [LedgerOrder.fixture(id: "A")])
        let context = OrderDateContext(
            now: OrdersFeatureTestSupport.now,
            calendar: TestEnvironment.fixedCalendar()
        )

        // When
        let outcome = state.requestOutcome(for: .edit("A"), context: context, formID: nil)

        // Then
        #expect(isNone(outcome))
    }

    /// 驗證編輯既有訂單缺少日期脈絡時，`requestOutcome` 回傳 `.none`，不呈現表單
    @Test
    func requestOutcome_編輯既有訂單缺少日期脈絡_回傳none() {
        // Given
        let state = OrdersFeatureTestSupport.makeState(orders: [LedgerOrder.fixture(id: "A")])

        // When
        let outcome = state.requestOutcome(for: .edit("A"), context: nil, formID: UUID(1))

        // Then
        #expect(isNone(outcome))
    }

    /// 驗證可合併的訂單發起合併，且清單與傳入都沒有日期脈絡時，`requestOutcome` 回傳 `.none`，不呈現候選清單
    @Test
    func requestOutcome_合併可合併訂單兩者皆無日期脈絡_回傳none() {
        // Given
        let state = OrdersFeatureTestSupport.makeRuleState()

        // When
        let outcome = state.requestOutcome(for: .merge("A"), context: nil, formID: nil)

        // Then
        #expect(isNone(outcome))
    }

    /// 驗證已合併的訂單發起合併時，`requestOutcome` 回傳 `.none`，不呈現候選清單
    @Test
    func requestOutcome_已合併訂單發起合併_回傳none() {
        // Given
        let state = OrdersFeatureTestSupport.makeRuleState()
        let context = OrderDateContext(
            now: OrdersFeatureTestSupport.now,
            calendar: TestEnvironment.fixedCalendar()
        )

        // When
        let outcome = state.requestOutcome(for: .merge("M"), context: context, formID: nil)

        // Then
        #expect(isNone(outcome))
    }

    /// 驗證單筆狀態變更時，`requestOutcome` 回傳交給寫入功能、帶著訂單 A 與 `shipping` 的狀態變更請求
    @Test
    func requestOutcome_單筆狀態變更_轉送寫入子層的請求() {
        // Given
        let state = OrdersFeatureTestSupport.makeState(orders: [LedgerOrder.fixture(id: "A")])

        // When
        let outcome = state.requestOutcome(
            for: .changeStatus(id: "A", status: .shipping),
            context: nil,
            formID: nil
        )

        // Then
        #expect(isStatusChangeRequest(outcome, id: "A", status: .shipping))
    }

    /// 驗證批次狀態變更時，`requestOutcome` 回傳交給寫入功能的批次請求，內容保留傳入的已選訂單與目標狀態
    @Test
    func requestOutcome_批次狀態變更_轉送寫入子層的請求() {
        // Given
        let state = OrdersFeatureTestSupport.makeState(orders: [LedgerOrder.fixture(id: "A")])
        let seenOrders = [SeenOrder(id: "A", status: .confirmed)]

        // When
        let outcome = state.requestOutcome(
            for: .batchStatusChange(orders: seenOrders, status: .shipping),
            context: nil,
            formID: nil
        )

        // Then
        #expect(isBatchStatusChangeRequest(outcome, orders: seenOrders, status: .shipping))
    }

    /// 驗證多類別篩選後要求 AI 摘要時，提示詞只含相符類別的商品明細，並列出全部已選類別
    ///
    /// - Throws: 未呈現 AI 摘要時由 `#require` 丟出
    @Test
    func requestOutcome_多類別篩選後要求摘要_只傳相符明細與完整範圍() throws {
        // Given
        let item = LedgerOrderItem(
            id: UUID(0),
            name: "保留商品",
            quantity: 2,
            unitPrice: 100
        )
        let excludedItem = LedgerOrderItem(
            id: UUID(1),
            name: "排除商品",
            quantity: 1,
            unitPrice: 5
        )
        var state = OrdersFeatureTestSupport.makeState(orders: [
            LedgerOrder.fixture(id: "A", items: [item], categories: ["美妝"]),
            LedgerOrder.fixture(id: "B", items: [item], categories: ["書籍"]),
            LedgerOrder.fixture(id: "C", items: [excludedItem], categories: ["食品"]),
        ])
        state.aiSummarySettings = OrderAISummarySettings(
            isEnabled: true,
            provider: .anthropic,
            model: "test-model"
        )
        state.list.dateContext = OrderDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.list.selectedCategories = ["書籍", "美妝"]

        // When
        let outcome = state.requestOutcome(for: .aiSummary, context: nil, formID: nil)

        // Then
        let summary = try #require(outcomeSummary(outcome))
        #expect(summary.model == "test-model")
        #expect(summary.prompt.contains("(已篩選類別：美妝、書籍)"))
        #expect(summary.prompt.contains("- [美妝] 保留商品 x2 @ 100 TWD"))
        #expect(summary.prompt.contains("- [書籍] 保留商品 x2 @ 100 TWD"))
        #expect(summary.prompt.contains("排除商品") == false)
    }
}

// MARK: - Private Method

private extension OrdersFeatureRequestOutcomeTests {

    /// 判斷請求結果是否為不套用任何變更
    ///
    /// - Parameter outcome: `requestOutcome` 回傳的請求結果
    /// - Returns: 結果為 `.none` 時為 `true`
    func isNone(_ outcome: OrdersRequestOutcome) -> Bool {
        guard case .none = outcome else {
            return false
        }
        return true
    }

    /// 判斷結果是否為指定訂單與狀態的單筆狀態變更寫入請求
    ///
    /// - Parameters:
    ///   - outcome: `requestOutcome` 回傳的請求結果
    ///   - id: 訂單識別值
    ///   - status: 新狀態
    /// - Returns: 結果是對應的單筆狀態變更寫入請求時為 `true`
    func isStatusChangeRequest(
        _ outcome: OrdersRequestOutcome,
        id: LedgerOrder.ID,
        status: OrderStatus
    ) -> Bool {
        guard case .write(.statusChangeRequested(let actualID, let actualStatus)) = outcome else {
            return false
        }
        return actualID == id && actualStatus == status
    }

    /// 判斷結果是否為指定訂單清單與狀態的批次狀態變更寫入請求
    ///
    /// - Parameters:
    ///   - outcome: `requestOutcome` 回傳的請求結果
    ///   - orders: 預期的已選訂單
    ///   - status: 目標狀態
    /// - Returns: 結果是對應的批次狀態變更寫入請求時為 `true`
    func isBatchStatusChangeRequest(
        _ outcome: OrdersRequestOutcome,
        orders: [SeenOrder],
        status: OrderStatus
    ) -> Bool {
        guard case .write(.batchStatusChangeRequested(let actualOrders, let actualStatus)) = outcome
        else {
            return false
        }
        return actualOrders == orders && actualStatus == status
    }

    /// 取出請求結果中要產生的 AI 摘要
    ///
    /// - Parameter outcome: `requestOutcome` 回傳的請求結果
    /// - Returns: 要產生的摘要；其他結果為 `nil`
    func outcomeSummary(_ outcome: OrdersRequestOutcome) -> AISummaryStoreFactory.Request? {
        guard case .presentAISummary(let request) = outcome else {
            return nil
        }
        return request
    }
}
