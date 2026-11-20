//
//  LookupNotice.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

/// 主檔管理畫面的一次性通知種類，決定通知的說明文字
enum LookupNotice: Equatable, Sendable {

    /// 新增主檔失敗
    case add

    /// 刪除主檔失敗
    case delete

    /// 改名失敗
    case rename

    /// 付款方式更正失敗
    case paymentMethodEdit

    /// 費用項目新增、修改或合併失敗，且名稱沒有改變
    case feeItemUpdate

    /// 費用項目寫入被業務規則拒絕，說明被拒的原因與引用的訂單來源
    ///
    /// - Parameter rejection: 服務回傳的拒絕原因
    case feeItemRejected(FeeItemRejection)

    /// 訂單來源新增、編輯或改名失敗，設定與名稱都不變
    case orderSourceUpdate

    /// 訂單來源寫入被業務規則拒絕，說明被拒的原因
    ///
    /// - Parameter rejection: 服務回傳的拒絕原因
    case orderSourceRejected(OrderSourceRejection)
}
