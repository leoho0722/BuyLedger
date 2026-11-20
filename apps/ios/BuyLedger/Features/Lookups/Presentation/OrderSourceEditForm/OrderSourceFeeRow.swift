//
//  OrderSourceFeeRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 訂單來源自身費用清單中的一列，序位由 `OrderSourceEditFormFeature.State` 依畫面順序配發
struct OrderSourceFeeRow: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 這一列在自身費用清單中的位置，從 0 起算，用來掛上無障礙識別碼
    let index: Int

    /// 這一列的費用草稿
    let draft: OrderSourceFeeDraft

    // MARK: - Computed Properties

    /// 費用項目名稱，同一清單內不重複，作為列的識別值
    var id: String {
        draft.feeItemName
    }
}
