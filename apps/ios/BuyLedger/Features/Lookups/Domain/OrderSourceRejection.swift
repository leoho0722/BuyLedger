//
//  OrderSourceRejection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 訂單來源寫入被業務規則拒絕的原因，不是持久化錯誤，被拒時不寫入任何資料
enum OrderSourceRejection: Equatable, Sendable {

    /// 訂單來源名稱去除前後空白後為空
    case emptyName

    /// 訂單來源的設定不合法
    ///
    /// - Parameter violation: 不合法的原因
    case invalidConfiguration(OrderSourceConfigurationViolation)

    /// 改名時新名稱已被其他訂單來源使用，且撞名處理方式為拒絕
    case nameAlreadyUsed
}

// MARK: - Computed Properties

extension OrderSourceRejection {

    /// 服務拒絕寫入時一次性通知的說明文字
    var message: LocalizedStringResource {
        switch self {
        case .invalidConfiguration(let violation):
            violation.message

        case .nameAlreadyUsed:
            "orders.lookup.message.orderSourceNameExists"

        case .emptyName:
            "orders.lookup.message.orderSourceNameRequired"
        }
    }
}
