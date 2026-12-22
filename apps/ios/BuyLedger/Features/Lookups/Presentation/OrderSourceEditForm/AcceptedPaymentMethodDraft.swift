//
//  AcceptedPaymentMethodDraft.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 訂單來源表單中一列接受的付款方式草稿，底下有它自己的費用
struct AcceptedPaymentMethodDraft: Equatable, Sendable {

    // MARK: - Properties

    /// 付款方式名稱，接受清單內不重複，也作為列的識別
    let paymentMethodName: String

    /// 這個付款方式底下的費用，同一清單內不重複
    let fees: [OrderSourceFeeDraft]

    /// 開啟表單時這一列保存的費用，改選付款方式後仍保留，用來判斷費率有沒有改動；新增的列為空
    let savedFees: [FeeItemValue]
}
