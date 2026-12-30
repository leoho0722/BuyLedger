//
//  OrderListDateSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單清單中同一天的訂單
struct OrderListDateSection: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 當天的起始時刻
    let id: Date

    /// 區段標題的內容
    let title: OrderDateSectionTitle

    /// 當天的訂單
    let items: [OrderListItem]
}

// MARK: - Init

extension OrderListDateSection {

    /// 由共用模組的區段與已經對映的列建立
    ///
    /// - Parameters:
    ///   - section: 共用模組的區段
    ///   - items: 這個區段已經對映的列
    init(_ section: SharedPresentation.orderlist.OrderListSection, items: [OrderListItem]) {
        let dayStart = EpochMilliseconds(section.dayStartEpochMillis).date
        self.init(
            id: dayStart,
            title: OrderDateSectionTitle(section.dayKind, dayStart: dayStart),
            items: items
        )
    }
}
