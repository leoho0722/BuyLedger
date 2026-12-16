//
//  OrderSourceConfigurationViolation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 訂單來源設定不合法的原因，編輯訂單來源的表單與服務共用同一組判斷
enum OrderSourceConfigurationViolation: Equatable, Sendable {

    /// 同一個費用項目同時出現在訂單來源自身的費用與某個接受的付款方式
    ///
    /// - Parameter feeItemName: 重複出現的費用項目名稱
    case feeItemOnSourceAndPaymentMethod(feeItemName: String)

    /// 同一個費用項目在同一個費用清單內出現多次
    ///
    /// - Parameter feeItemName: 重複出現的費用項目名稱
    case duplicateFeeItem(feeItemName: String)

    /// 同一個付款方式在接受清單內出現多次
    ///
    /// - Parameter paymentMethodName: 重複出現的付款方式名稱
    case duplicateAcceptedPaymentMethod(paymentMethodName: String)

    /// 引用了費用項目主檔沒有的費用項目
    ///
    /// - Parameter feeItemName: 不存在的費用項目名稱
    case unknownFeeItem(feeItemName: String)

    /// 引用了付款方式主檔沒有的付款方式
    ///
    /// - Parameter paymentMethodName: 不存在的付款方式名稱
    case unknownPaymentMethod(paymentMethodName: String)

    /// 費用的數值依該費用項目的計算方式不合法：比例不在 0 至 1 之間，或固定金額為負數
    ///
    /// - Parameter feeItemName: 數值不合法的費用項目名稱
    case invalidValue(feeItemName: String)
}

// MARK: - Computed Properties

extension OrderSourceConfigurationViolation {

    /// 不變式被違反時的說明文字，表單與一次性通知共用，名稱帶入位置參數
    var message: LocalizedStringResource {
        switch self {
        case .feeItemOnSourceAndPaymentMethod(let feeItemName):
            LocalizedStringResource(
                "orders.lookup.message.orderSourceFeeOnBoth",
                defaultValue: "\(feeItemName)"
            )

        case .duplicateFeeItem(let feeItemName):
            LocalizedStringResource(
                "orders.lookup.message.orderSourceFeeDuplicate",
                defaultValue: "\(feeItemName)"
            )

        case .duplicateAcceptedPaymentMethod(let paymentMethodName):
            LocalizedStringResource(
                "orders.lookup.message.orderSourcePaymentDuplicate",
                defaultValue: "\(paymentMethodName)"
            )

        case .unknownFeeItem(let feeItemName):
            LocalizedStringResource(
                "orders.lookup.message.orderSourceFeeUnknown",
                defaultValue: "\(feeItemName)"
            )

        case .unknownPaymentMethod(let paymentMethodName):
            LocalizedStringResource(
                "orders.lookup.message.orderSourcePaymentUnknown",
                defaultValue: "\(paymentMethodName)"
            )

        case .invalidValue(let feeItemName):
            LocalizedStringResource(
                "orders.lookup.message.orderSourceFeeInvalidValue",
                defaultValue: "\(feeItemName)"
            )
        }
    }
}
