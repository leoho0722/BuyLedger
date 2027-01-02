//
//  LedgerOrderItem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import Foundation

/// 訂單中的商品項目
struct LedgerOrderItem: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 商品項目的穩定識別值
    let id: UUID

    /// 商品名稱
    var name: String

    /// 商品數量
    var quantity: Int

    /// 商品單價
    var unitPrice: Decimal

    // MARK: - Init

    /// 建立一筆訂單項目
    ///
    /// - Parameters:
    ///   - id: 商品項目的穩定識別值
    ///   - name: 商品名稱
    ///   - quantity: 商品數量
    ///   - unitPrice: 商品單價
    init(
        id: UUID,
        name: String,
        quantity: Int,
        unitPrice: Decimal
    ) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.unitPrice = unitPrice
    }
}

// MARK: - Computed Properties

extension LedgerOrderItem {

    /// 商品在原始幣別中的小計
    var subtotal: Decimal {
        unitPrice * Decimal(quantity)
    }
}
