//
//  FeeItemViolation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 費用項目的值不合法的原因，新增與編輯費用項目的表單與服務共用同一組判斷
enum FeeItemViolation: CaseIterable, Sendable {

    /// 名稱去除前後空白後為空
    case emptyName

    /// 比例不在 0 至 1 之間 (含 0 與 1)
    case rateOutOfRange

    /// 固定金額為負數
    case negativeFixedAmount
}
