//
//  OrderEditPicker.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單表單推入的選擇器
enum OrderEditPicker: CaseIterable, Hashable, Sendable {

    /// 訂單來源
    case orderSource

    /// 商品類別
    case category

    /// 付款方式
    case paymentMethod

    /// 對帳狀態
    case reconciliationStatus

    /// 開團，只有合併訂單使用
    case campaign

    /// 幣別
    case currency

    /// 要加入其他成本的費用項目
    case feeItem
}

// MARK: - Init

extension OrderEditPicker {

    /// 由共用模組的選擇器建立
    ///
    /// - Parameter picker: 共用模組的選擇器
    init(_ picker: SharedPresentation.orderedit.OrderEditPicker) {
        switch picker {
        case .ORDER_SOURCE:
            self = .orderSource

        case .CATEGORY:
            self = .category

        case .PAYMENT_METHOD:
            self = .paymentMethod

        case .RECONCILIATION_STATUS:
            self = .reconciliationStatus

        case .CAMPAIGN:
            self = .campaign

        case .CURRENCY:
            self = .currency

        case .FEE_ITEM:
            self = .feeItem
        }
    }
}

// MARK: - Computed Properties

extension OrderEditPicker {

    /// 交給共用模組的選擇器
    var sharedPicker: SharedPresentation.orderedit.OrderEditPicker {
        switch self {
        case .orderSource:
            .ORDER_SOURCE

        case .category:
            .CATEGORY

        case .paymentMethod:
            .PAYMENT_METHOD

        case .reconciliationStatus:
            .RECONCILIATION_STATUS

        case .campaign:
            .CAMPAIGN

        case .currency:
            .CURRENCY

        case .feeItem:
            .FEE_ITEM
        }
    }
}
