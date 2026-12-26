//
//  SeenOrder.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 畫面上的一筆訂單，只更新單一欄位時用來判斷訂單是否在畫面不知情時被合併
struct SeenOrder: Equatable, Sendable {

    // MARK: - Properties

    /// 訂單編號
    let id: LedgerOrder.ID

    /// 畫面上的狀態
    let status: OrderStatus
}

// MARK: - Init

extension SeenOrder {

    /// 以畫面上的訂單建立；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameter order: 畫面上的訂單
    init(_ order: LedgerOrder) {
        self.init(id: order.id, status: order.status)
    }
}
