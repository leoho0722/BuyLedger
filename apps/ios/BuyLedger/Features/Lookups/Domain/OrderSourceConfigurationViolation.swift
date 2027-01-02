//
//  OrderSourceConfigurationViolation.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation

/// 訂單來源設定不合法的原因，編輯訂單來源的表單與服務共用同一組判斷
struct OrderSourceConfigurationViolation: Equatable, Sendable {

    // MARK: - Properties

    /// 不合法的種類
    let kind: Kind

    /// 原因指向的費用項目或付款方式名稱
    let itemName: String
}

// MARK: - Nested Types

extension OrderSourceConfigurationViolation {

    /// 不合法的種類
    enum Kind: Equatable, Sendable {

        /// 同一個費用項目同時出現在訂單來源自身的費用與某個接受的付款方式
        case feeItemOnSourceAndPaymentMethod

        /// 同一個費用項目在同一個費用清單內出現多次
        case duplicateFeeItem

        /// 同一個付款方式在接受清單內出現多次
        case duplicateAcceptedPaymentMethod

        /// 引用了費用項目主檔沒有的費用項目
        case unknownFeeItem

        /// 引用了付款方式主檔沒有的付款方式
        case unknownPaymentMethod

        /// 費用的數值依該費用項目的計算方式不合法：比例不在 0 至 1 之間，或固定金額為負數
        case invalidValue
    }
}

// MARK: - Computed Properties

extension OrderSourceConfigurationViolation {

    /// 不變式被違反時的說明文字，表單與一次性通知共用，名稱帶入位置參數
    var message: LocalizedStringResource {
        switch kind {
        case .feeItemOnSourceAndPaymentMethod:
            LocalizedStringResource(
                "orders.lookup.message.orderSourceFeeOnBoth",
                defaultValue: "\(itemName)"
            )

        case .duplicateFeeItem:
            LocalizedStringResource(
                "orders.lookup.message.orderSourceFeeDuplicate",
                defaultValue: "\(itemName)"
            )

        case .duplicateAcceptedPaymentMethod:
            LocalizedStringResource(
                "orders.lookup.message.orderSourcePaymentDuplicate",
                defaultValue: "\(itemName)"
            )

        case .unknownFeeItem:
            LocalizedStringResource(
                "orders.lookup.message.orderSourceFeeUnknown",
                defaultValue: "\(itemName)"
            )

        case .unknownPaymentMethod:
            LocalizedStringResource(
                "orders.lookup.message.orderSourcePaymentUnknown",
                defaultValue: "\(itemName)"
            )

        case .invalidValue:
            LocalizedStringResource(
                "orders.lookup.message.orderSourceFeeInvalidValue",
                defaultValue: "\(itemName)"
            )
        }
    }
}
