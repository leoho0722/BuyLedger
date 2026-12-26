//
//  CustomerSummary.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation

/// 客戶頁一位客戶的彙總列
struct CustomerSummary: Equatable, Sendable {

    // MARK: - Properties

    /// 客戶姓名
    let name: String

    /// 客戶分級
    let tier: CustomerTier

    /// 依營收歸屬口徑計入的訂單筆數
    let orderCount: Int

    /// 累計消費 (NT$)，共用模組交出的字串讀不懂時為 `nil`
    let totalSpent: Decimal?

    /// 最近一筆訂單的日期
    let lastOrderDate: Date
}

// MARK: - Init

extension CustomerSummary {

    /// 由共用模組的客戶列建立
    ///
    /// - Parameters:
    ///   - item: 共用模組的客戶列
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ item: SharedPresentation.customers.CustomerItem, reader: SharedFieldReader) {
        let tier: CustomerTier
        switch item.tier {
        case .NEW:
            tier = .new

        case .REGULAR:
            tier = .regular

        case .VIP:
            tier = .vip
        }
        self.init(
            name: item.name,
            tier: tier,
            orderCount: Int(item.orderCount),
            totalSpent: reader.decimal(item.totalSpent, field: "totalSpent"),
            lastOrderDate: EpochMilliseconds(item.lastOrderEpochMillis).date
        )
    }
}

// MARK: - Identifiable

extension CustomerSummary: Identifiable {

    /// 以客戶姓名為識別值，同名客戶在共用模組已合併成一列
    var id: String {
        name
    }
}
