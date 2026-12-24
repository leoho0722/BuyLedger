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

    /// 顯示在頭像上的姓名縮寫
    let initials: String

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
    ///   - recordFault: 金額讀不懂時寫下紀錄，內容只有欄位名稱
    init(
        _ item: SharedPresentation.customers.CustomerItem,
        recordFault: (_ message: String) -> Void
    ) {
        let totalSpent: Decimal?
        do throws(CanonicalDecimalError) {
            totalSpent = try CanonicalDecimal(parsing: item.totalSpent).value
        } catch {
            totalSpent = nil
            // 錯誤帶有原字串，只寫欄位名稱，不把金額寫進紀錄
            recordFault("客戶列的金額讀不懂：totalSpent")
        }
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
            initials: item.initials,
            tier: tier,
            orderCount: Int(item.orderCount),
            totalSpent: totalSpent,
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
