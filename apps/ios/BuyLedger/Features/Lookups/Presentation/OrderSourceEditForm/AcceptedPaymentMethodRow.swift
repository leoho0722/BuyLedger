//
//  AcceptedPaymentMethodRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 訂單來源表單中接受的付款方式的區段，序位與底下費用列由 `OrderSourceEditFormFeature.State` 配發
struct AcceptedPaymentMethodRow: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 這個區段在接受的付款方式清單中的位置，從 0 起算，用來掛上無障礙識別碼
    let index: Int

    /// 這個區段的付款方式草稿
    let draft: AcceptedPaymentMethodDraft

    /// 底下的費用列，序位在所有付款方式的費用列之間攤平連續編號
    let fees: [PaymentFeeRow]

    // MARK: - Computed Properties

    /// 付款方式名稱，同一清單內不重複，作為區段的識別值
    var id: String {
        draft.paymentMethodName
    }
}
