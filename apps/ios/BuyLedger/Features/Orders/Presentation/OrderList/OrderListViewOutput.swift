//
//  OrderListViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 訂單清單交給父層處理的輸出
enum OrderListViewOutput: Equatable, Sendable {

    /// 前往另一個畫面
    ///
    /// - Parameter destination: 要前往的目的地
    case navigate(AppDestination)

    /// 開啟 AI 摘要
    ///
    /// - Parameters:
    ///   - prompt: 交給模型的內容
    ///   - providerID: 使用的供應商識別碼
    ///   - chosenModel: 使用者選擇的模型；`nil` 代表跟隨預設
    case aiSummaryRequested(prompt: String, providerID: String, chosenModel: String?)

    /// 搜尋或篩選條件改變；正在看的訂單沒有列出時，父層收合它的詳情
    case filtersChanged

    /// 日期改變後，日期區間多排除了一些原本列出的訂單；父層只收合這些訂單的詳情
    ///
    /// - Parameter orderIDs: 這次才被排除的訂單編號
    case ordersExcludedByDatePeriod(orderIDs: [LedgerOrder.ID])

    /// 訂單已經不存在，父層關閉它的詳情與編輯表單
    ///
    /// - Parameter orderID: 不存在的訂單編號
    case orderRemoved(orderID: LedgerOrder.ID)
}

// MARK: - Init

extension OrderListViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// 列出每個種類、沒有 `default`，共用模組新增輸出時編譯失敗
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.orderlist.OrderListOutput) {
        switch output.sealedType() {
        case .navigate(let navigate):
            self = .navigate(AppDestination(navigate.value.destination))

        // Swift Export 只把 case 名稱的第一個字母轉成小寫，所以縮寫的第二個字母仍是大寫
        case .aISummaryRequested(let aiSummaryRequested):
            self = .aiSummaryRequested(
                prompt: aiSummaryRequested.value.prompt,
                providerID: aiSummaryRequested.value.providerId,
                chosenModel: aiSummaryRequested.value.chosenModel
            )

        case .filtersChanged:
            self = .filtersChanged

        case .ordersExcludedByDatePeriod(let ordersExcludedByDatePeriod):
            self = .ordersExcludedByDatePeriod(orderIDs: ordersExcludedByDatePeriod.value.orderIds)

        case .orderRemoved(let orderRemoved):
            self = .orderRemoved(orderID: orderRemoved.value.orderId)
        }
    }
}
