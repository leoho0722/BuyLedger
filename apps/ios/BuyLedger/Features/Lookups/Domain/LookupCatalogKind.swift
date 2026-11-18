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
        }
    }

    /// 更多頁主檔入口的說明文字
    var entrySubtitle: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.lookup.message.manageOrderSources"

        case .category:
            "orders.lookup.message.manageItemCategories"

        case .paymentMethod:
            "orders.lookup.message.managePaymentMethods"

        case .reconciliationStatus:
            "orders.lookup.message.manageReconciliationStatuses"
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
        }
    }

    /// 主檔清單空白時顯示的標題
    var emptyTitle: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.edit.label.sources"

        case .category:
            "orders.edit.label.categories"

        case .paymentMethod:
            "orders.edit.label.paymentMethods"

        case .reconciliationStatus:
            "orders.edit.label.reconciliationStatuses"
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
        }
    }

    /// 新增主檔表單的補充說明
    var addFormMessage: LocalizedStringResource {
        switch self {
        case .orderSource:
            "orders.lookup.message.enterNewOrder"

        case .category:
            "orders.lookup.message.enterNewItem"

        case .paymentMethod:
            "orders.lookup.message.enterNewPayment"

        case .reconciliationStatus:
            "orders.lookup.message.enterNewReconciliation"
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
        }
    }
}
