//
//  OrderEditViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 訂單表單交給父層處理的輸出
enum OrderEditViewOutput: Equatable, Sendable {

    /// 要關閉表單
    case closeRequested

    /// 已新增訂單
    ///
    /// - Parameter orderID: 新訂單的編號
    case orderCreated(orderID: String)

    /// 已儲存既有訂單的修改
    ///
    /// - Parameter orderID: 訂單編號
    case orderUpdated(orderID: String)

    /// 已合併訂單，來源訂單不再顯示
    ///
    /// - Parameters:
    ///   - orderID: 合併後的訂單編號
    ///   - sourceIDs: 兩筆來源訂單的編號
    case ordersMerged(orderID: String, sourceIDs: [String])
}

// MARK: - Init

extension OrderEditViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.orderedit.OrderEditOutput) {
        switch output.sealedType() {
        case .closeRequested:
            self = .closeRequested

        case .orderCreated(let created):
            self = .orderCreated(orderID: created.value.orderId)

        case .orderUpdated(let updated):
            self = .orderUpdated(orderID: updated.value.orderId)

        case .ordersMerged(let merged):
            self = .ordersMerged(
                orderID: merged.value.orderId,
                sourceIDs: merged.value.sourceIds
            )
        }
    }
}
