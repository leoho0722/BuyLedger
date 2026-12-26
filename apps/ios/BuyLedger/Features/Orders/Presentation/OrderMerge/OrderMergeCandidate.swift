//
//  OrderMergeCandidate.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 合併候選清單的一筆訂單
struct OrderMergeCandidate: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 訂單編號
    let id: LedgerOrder.ID

    /// 客戶名稱
    let customerName: String

    /// 商品摘要，每項商品一行；沒有商品時為 `nil`
    let itemSummary: String?

    /// 有內容的商品類別名稱
    let categories: [String]

    /// 客戶實付金額 (NT$)，共用模組交出的字串讀不懂時為 `nil`
    let chargedAmount: Decimal?

    /// 訂單日期
    let date: Date
}

// MARK: - Init

extension OrderMergeCandidate {

    /// 由共用模組的候選訂單建立
    ///
    /// - Parameters:
    ///   - candidate: 共用模組的候選訂單
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ candidate: SharedPresentation.ordermerge.OrderMergeCandidate,
        reader: SharedFieldReader
    ) {
        self.init(
            id: candidate.id,
            customerName: candidate.customerName,
            itemSummary: candidate.itemSummary,
            categories: candidate.categories,
            chargedAmount: reader.decimal(
                candidate.chargedAmount,
                field: "sections.candidates.chargedAmount"
            ),
            date: EpochMilliseconds(candidate.dateEpochMillis).date
        )
    }
}

// MARK: - Computed Properties

extension OrderMergeCandidate {

    /// 訂單列顯示的值，右欄是客戶實付；沒有商品時和訂單清單使用同一段文字
    var rowContent: OrderRowContent {
        OrderRowContent(
            customerName: customerName,
            date: date,
            itemSummary: itemSummary ?? LedgerOrder.emptyItemSummary,
            categories: categories,
            trailing: .chargedAmount(chargedAmount)
        )
    }
}
