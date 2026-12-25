//
//  OrderDateSectionTitle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單日期區段標題的內容，由 `OrderDateSectionTitleFormatStyle` 轉成文字
enum OrderDateSectionTitle: Equatable, Sendable {

    /// 今天
    case today

    /// 昨天
    case yesterday

    /// 今年較早或較晚的一天，顯示月日與星期
    ///
    /// - Parameter day: 當天的起始時刻
    case sameYear(Date)

    /// 其他年份的一天，顯示年月日
    ///
    /// - Parameter day: 當天的起始時刻
    case otherYear(Date)
}

// MARK: - Init

extension OrderDateSectionTitle {

    /// 由共用模組的區段種類建立
    ///
    /// 列出每個種類、沒有 `default`，共用模組新增種類時編譯失敗
    ///
    /// - Parameters:
    ///   - kind: 共用模組的區段種類
    ///   - dayStart: 當天的起始時刻
    init(_ kind: SharedPresentation.orderlist.OrderListSectionKind, dayStart: Date) {
        switch kind {
        case .TODAY:
            self = .today

        case .YESTERDAY:
            self = .yesterday

        case .SAME_YEAR:
            self = .sameYear(dayStart)

        case .OTHER_YEAR:
            self = .otherYear(dayStart)
        }
    }
}
