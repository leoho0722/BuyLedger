//
//  OrderEditConflictField.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 在別處改過的一個欄位，並列目前的內容與使用者輸入的內容
struct OrderEditConflictField: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 欄位的識別碼，在一次衝突裡不重複
    let id: String

    /// 欄位名稱，和表單上的標題相同
    let title: LocalizedStringResource

    /// 帳本目前的內容
    let current: OrderEditConflictValue

    /// 使用者在表單輸入的內容
    let entered: OrderEditConflictValue
}

// MARK: - Init

extension OrderEditConflictField {

    /// 由共用模組的衝突欄位建立
    ///
    /// - Parameters:
    ///   - conflict: 共用模組的衝突欄位
    ///   - reader: 讀取以字串交出的數值
    ///   - photoOrderID: 已存檔的照片所屬的訂單編號
    @MainActor
    init(
        _ conflict: SharedPresentation.orderedit.OrderConflictField,
        reader: SharedFieldReader,
        photoOrderID: String?
    ) {
        self.init(
            id: conflict.field.description,
            title: Self.title(of: conflict.field),
            current: OrderEditConflictValue(
                conflict.current,
                field: conflict.field,
                reader: reader,
                photoOrderID: photoOrderID
            ),
            entered: OrderEditConflictValue(
                conflict.entered,
                field: conflict.field,
                reader: reader,
                photoOrderID: photoOrderID
            )
        )
    }
}

// MARK: - Private Method

private extension OrderEditConflictField {

    /// 取得欄位的名稱
    ///
    /// - Parameter field: 共用模組的欄位
    /// - Returns: 和表單標題相同的名稱
    static func title(
        of field: SharedPresentation.orderedit.OrderEditField
    ) -> LocalizedStringResource {
        switch field {
        case .CUSTOMER_NAME:
            "orders.list.label.customerName"

        case .ORDER_SOURCE:
            "orders.detail.label.orderSource"

        case .CATEGORIES:
            "orders.list.label.itemCategory"

        case .DATE:
            "orders.edit.label.orderDate"

        case .STATUS:
            "orders.list.label.status"

        case .CURRENCY:
            "orders.edit.label.currency"

        case .PAYMENT_METHOD:
            "orders.list.label.paymentMethod"

        case .RECONCILIATION_STATUS:
            "orders.edit.label.reconciliationStatus"

        case .CHARGED_AMOUNT:
            "orders.edit.label.customerPayment"

        case .CARDLESS_DEDUCTION:
            "orders.detail.label.cardlessDeduction"

        case .CARDLESS_SUPPLEMENT:
            "orders.detail.label.cardlessTopup"

        case .CAMPAIGNS:
            "orders.detail.title.campaigns"

        case .PAYMENT_RECEIPT_STATUS:
            "orders.edit.label.paymentStatus"

        case .ITEM_COST:
            "orders.edit.label.itemCost"

        case .FOREIGN_DOMESTIC_SHIPPING:
            "orders.detail.label.foreignLocalShipping"

        case .INTERNATIONAL_SHIPPING:
            "orders.detail.label.internationalShipping"

        case .DOMESTIC_SHIPPING:
            "orders.detail.label.localShipping"

        case .FEES:
            "orders.lookup.label.feeItem"

        case .ITEMS:
            "orders.detail.label.itemDetails"

        case .NOTES:
            "orders.detail.label.notes"

        case .PHOTOS:
            "orders.edit.label.orderPhotos"
        }
    }
}
