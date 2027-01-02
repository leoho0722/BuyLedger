//
//  LookupCatalogKind.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import Foundation

/// 主檔目錄涵蓋的全部種類，讀取失敗追蹤與逐種類替換都以它為單位
enum LookupCatalogKind: CaseIterable, Sendable {

    /// 訂單來源主檔
    case orderSource

    /// 商品類別主檔
    case category

    /// 付款方式主檔
    case paymentMethod

    /// 對帳狀態主檔
    case reconciliationStatus

    /// 費用項目主檔
    case feeItem
}

// MARK: - Computed Properties

extension LookupCatalogKind {

    /// 主檔管理頁的導覽標題
    var title: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.lookup.label.orderSources"

        case .category:
            "orders.lookup.label.itemCategories"

        case .paymentMethod:
            "orders.detail.label.paymentMethods"

        case .reconciliationStatus:
            "orders.lookup.label.reconciliationStatuses"

        case .feeItem:
            "orders.lookup.label.feeItems"
        }
    }

    /// 更多頁主檔入口的標題
    var entryTitle: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.detail.label.orderSource"

        case .category:
            "orders.list.label.itemCategory"

        case .paymentMethod:
            "orders.list.label.paymentMethod"

        case .reconciliationStatus:
            "orders.edit.label.reconciliationStatus"

        case .feeItem:
            "orders.lookup.label.feeItem"
        }
    }

    /// 更多頁主檔入口使用的 SF Symbol 名稱
    var systemImage: String {
        switch self {
        case .orderSource:
            "bag"

        case .category:
            "tag"

        case .paymentMethod:
            "creditcard"

        case .reconciliationStatus:
            "checkmark.seal"

        case .feeItem:
            "percent"
        }
    }

    /// 管理頁新增按鈕的標題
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

        case .feeItem:
            "orders.edit.label.addFeeItem"
        }
    }

    /// 主檔清單空白時顯示的標題
    var emptyTitle: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.edit.label.noSources"

        case .category:
            "orders.edit.label.noCategories"

        case .paymentMethod:
            "orders.edit.label.noPaymentMethods"

        case .reconciliationStatus:
            "orders.edit.label.noReconciliationStatuses"

        case .feeItem:
            "orders.edit.label.noFeeItems"
        }
    }

    /// 主檔清單空白時顯示的操作說明
    var emptyDescription: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.lookup.message.useAddSource"

        case .category:
            "orders.lookup.message.useAddCategory"

        case .paymentMethod:
            "orders.lookup.message.useAddPayment"

        case .reconciliationStatus:
            "orders.lookup.message.useAddReconciliation"

        case .feeItem:
            "orders.lookup.message.useAddFeeItem"
        }
    }

    /// 新增主檔表單的標題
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

        case .feeItem:
            "orders.edit.label.addFeeItem"
        }
    }

    /// 新增主檔表單的補充說明
    var addFormMessage: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.lookup.message.enterNewOrderSource"

        case .category:
            "orders.lookup.message.enterNewItemCategory"

        case .paymentMethod:
            "orders.lookup.message.enterNewPaymentMethod"

        case .reconciliationStatus:
            "orders.lookup.message.enterNewReconciliation"

        case .feeItem:
            "orders.lookup.message.enterNewFeeItem"
        }
    }

    /// 新增、改名與編輯表單中名稱欄位的提示文字
    var nameFieldPlaceholder: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.edit.label.sourceName"

        case .category:
            "orders.edit.label.categoryName"

        case .paymentMethod:
            "orders.detail.label.paymentMethodName"

        case .reconciliationStatus:
            "orders.edit.label.reconciliationStatusName"

        case .feeItem:
            "orders.edit.label.feeItemName"
        }
    }
}
