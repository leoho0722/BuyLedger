//
//  OrderDetailItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單詳情商品明細的一列
struct OrderDetailItem: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 商品的識別值
    let id: String

    /// 商品名稱
    let name: String

    /// 數量
    let quantity: Int

    /// 小計，單位是訂單的交易幣別；共用模組交出的字串讀不懂時為 `nil`
    let subtotal: Decimal?
}

// MARK: - Init

extension OrderDetailItem {

    /// 由共用模組的商品明細建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的商品明細
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ item: SharedPresentation.orderdetail.OrderDetailItem, reader: SharedFieldReader) {
        self.init(
            id: item.id,
            name: item.name,
            quantity: Int(item.quantity),
            subtotal: reader.decimal(item.subtotal, field: "items.subtotal")
        )
    }
}
