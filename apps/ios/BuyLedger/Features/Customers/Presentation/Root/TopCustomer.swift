//
//  TopCustomer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 客戶頁強調區塊的一個名次
struct TopCustomer: Equatable, Sendable {

    // MARK: - Properties

    /// 名次，由 1 起算，依累計消費由高到低
    let rank: Int

    /// 客戶彙總列
    let customer: CustomerSummary
}

// MARK: - Identifiable

extension TopCustomer: Identifiable {

    /// 沿用客戶列的識別值
    var id: String {
        customer.id
    }
}
