//
//  PaymentFeeRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 接受的付款方式底下費用的一列，序位在所有付款方式的費用列之間攤平連續編號
struct PaymentFeeRow: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 這一列在所有付款方式費用列中的位置，從 0 起算，用來掛上無障礙識別碼
    let index: Int

    /// 這一列所屬付款方式的名稱，組出費用選項與更新草稿時使用
    let paymentMethodName: String

    /// 這一列的費用草稿
    let draft: OrderSourceFeeDraft

    // MARK: - Computed Properties

    /// 費用項目名稱，同一付款方式底下不重複，作為列的識別值
    var id: String {
        draft.feeItemName
    }
}
