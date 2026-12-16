//
//  OrderSourceEditProblem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 訂單來源表單送出被擋下的原因，顯示在表單上
enum OrderSourceEditProblem: Equatable, Sendable {

    /// 名稱去除前後空白後為空
    case emptyName

    /// 設定不符不變式，說明見 `OrderSourceConfigurationViolation`
    ///
    /// - Parameter violation: 第一個違反的不變式
    case invalidConfiguration(OrderSourceConfigurationViolation)
}

// MARK: - Computed Properties

extension OrderSourceEditProblem {

    /// 表單上顯示的說明文字
    var message: LocalizedStringResource {
        switch self {
        case .emptyName:
            "orders.lookup.message.orderSourceNameRequired"

        case .invalidConfiguration(let violation):
            violation.message
        }
    }
}
