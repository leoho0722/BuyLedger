//
//  OrderEditItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單表單裡的一筆商品明細
///
/// - Note: 數量與單價讀不懂時為 `nil`，不提供編輯
struct OrderEditItem: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 這筆明細在表單裡的識別碼
    let id: String

    /// 商品名稱
    let name: String

    /// 數量
    let quantity: Int?

    /// 原始幣別的單價
    let unitPrice: Decimal?
}

// MARK: - Init

extension OrderEditItem {

    /// 由共用模組的商品明細建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的商品明細
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ item: SharedPresentation.orderedit.OrderEditItem, reader: SharedFieldReader) {
        self.init(
            id: item.id,
            name: item.name,
            quantity: reader.decimal(item.quantity.value, field: "itemQuantity").map {
                NSDecimalNumber(decimal: $0).intValue
            },
            unitPrice: reader.decimal(item.unitPrice.value, field: "itemUnitPrice")
        )
    }
}

// MARK: - Computed Properties

extension OrderEditItem {

    /// 含商品數量的文字；數量讀不懂時為 `nil`
    var quantityText: LocalizedStringResource? {
        quantity.map {
            LocalizedStringResource("orders.detail.label.quantity", defaultValue: "\($0)")
        }
    }
}
