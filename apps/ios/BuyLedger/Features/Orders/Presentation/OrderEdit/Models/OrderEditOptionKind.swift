//
//  OrderEditOptionKind.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 可以在訂單表單新增的主檔種類
enum OrderEditOptionKind: CaseIterable, Sendable {

    /// 訂單來源
    case orderSource

    /// 商品類別
    case category

    /// 付款方式
    case paymentMethod

    /// 對帳狀態
    case reconciliationStatus
}

// MARK: - Init

extension OrderEditOptionKind {

    /// 由共用模組的主檔種類建立
    ///
    /// - Parameter kind: 共用模組的主檔種類
    init(_ kind: SharedPresentation.orderedit.OrderEditOptionKind) {
        switch kind {
        case .ORDER_SOURCE:
            self = .orderSource

        case .CATEGORY:
            self = .category

        case .PAYMENT_METHOD:
            self = .paymentMethod

        case .RECONCILIATION_STATUS:
            self = .reconciliationStatus
        }
    }
}

// MARK: - Computed Properties

extension OrderEditOptionKind {

    /// 交給共用模組的主檔種類
    var sharedKind: SharedPresentation.orderedit.OrderEditOptionKind {
        switch self {
        case .orderSource:
            .ORDER_SOURCE

        case .category:
            .CATEGORY

        case .paymentMethod:
            .PAYMENT_METHOD

        case .reconciliationStatus:
            .RECONCILIATION_STATUS
        }
    }

    /// 選擇器上新增按鈕的文字
    var addButtonTitle: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.edit.label.addSource"

        case .category:
            "orders.edit.label.addCategory"

        case .paymentMethod:
            "orders.edit.label.addPaymentMethod"

        case .reconciliationStatus:
            "orders.edit.label.addStatus"
        }
    }

    /// 新增選項頁的導覽標題
    var addFormTitle: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.edit.label.addOrderSource"

        case .category:
            "orders.edit.label.addItemCategory"

        case .paymentMethod:
            "orders.edit.label.addPaymentMethod"

        case .reconciliationStatus:
            "orders.edit.label.addStatus"
        }
    }

    /// 新增選項頁上說明要輸入什麼的文字
    var addFormMessage: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.edit.message.enterNewOrderSource"

        case .category:
            "orders.edit.message.enterNewItemCategory"

        case .paymentMethod:
            "orders.edit.message.enterNewPaymentMethod"

        case .reconciliationStatus:
            "orders.edit.message.enterNewReconciliation"
        }
    }

    /// 名稱欄的提示文字
    var namePlaceholder: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.edit.label.sourceName"

        case .category:
            "orders.edit.label.categoryName"

        case .paymentMethod:
            "orders.detail.label.paymentMethodName"

        case .reconciliationStatus:
            "orders.edit.label.reconciliationStatusName"
        }
    }

    /// 新增失敗時顯示給使用者的說明
    var additionFailureMessage: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.general.message.orderSourceAdditionFailed"

        case .category:
            "orders.general.message.categoryAdditionFailed"

        case .paymentMethod:
            "orders.general.message.paymentMethodAdditionFailed"

        case .reconciliationStatus:
            "orders.general.message.reconciliationStatusAdditionFailed"
        }
    }
}
