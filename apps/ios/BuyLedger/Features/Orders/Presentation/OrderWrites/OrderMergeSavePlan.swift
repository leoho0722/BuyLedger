//
//  OrderMergeSavePlan.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import Foundation

/// 合併寫入所需的新訂單與來源，以及樂觀更新前後的內容
struct OrderMergeSavePlan: Equatable, Sendable {

    // MARK: - Properties

    /// 要建立的合併結果
    let order: LedgerOrder

    /// 計算合併草稿時的來源訂單，寫入時用來核對目前保存的內容
    let sources: [LedgerOrder]

    /// 樂觀更新前畫面上的來源訂單，寫入失敗時回復
    let previousSources: [LedgerOrder]

    /// 同時包含新增結果與來源已合併狀態的樂觀更新快照
    let updatedOrders: [LedgerOrder]

    // MARK: - Init

    /// 依現有訂單與合併草稿計算一次寫入需要的內容
    ///
    /// - Parameters:
    ///   - edit: 合併確認表單
    ///   - orders: 合併前的訂單
    ///   - newOrderID: 新訂單完整編號來源
    init(edit: OrderEditFeature.State, orders: [LedgerOrder], newOrderID: () -> String) {
        let result = edit.draft.resolveWriteResult(
            original: nil,
            photos: edit.photos,
            mergeSources: edit.mergeSources,
            paymentMethodFlags: edit.selectedPaymentMethodFlags,
            newOrderID: newOrderID
        )
        let sourceIDs = Set(edit.mergeSourceIDs)
        self.order = result.order
        self.sources = edit.mergeSources
        self.previousSources = orders.filter { sourceIDs.contains($0.id) }
        self.updatedOrders = [result.order] + orders.map { order in
            sourceIDs.contains(order.id) ? order.withStatus(.merged) : order
        }
    }
}

// MARK: - Computed Properties

extension OrderMergeSavePlan {

    /// 來源訂單的編號，主訂單在前
    var sourceIDs: [LedgerOrder.ID] {
        sources.map(\.id)
    }
}

// MARK: - Internal Method

extension OrderMergeSavePlan {

    /// 移除合併結果並回復來源訂單；其他訂單維持目前的內容，等待期間的變更不會被蓋掉
    ///
    /// - Parameter orders: 目前畫面上的訂單，直接就地修改
    func rollback(_ orders: inout [LedgerOrder]) {
        if let index = orders.firstIndex(where: { $0.id == order.id }) {
            orders.remove(at: index)
        }
        for source in previousSources {
            if let index = orders.firstIndex(where: { $0.id == source.id }) {
                orders[index] = source
            }
        }
    }
}
