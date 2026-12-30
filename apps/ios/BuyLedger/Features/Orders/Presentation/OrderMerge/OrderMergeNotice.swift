//
//  OrderMergeNotice.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 合併流程中沒有辦法繼續時要告知使用者的事
enum OrderMergeNotice: Equatable, Sendable {

    /// 選取的訂單讀取失敗，可以重新點選
    case loadFailed

    /// 要合併的訂單已經刪除或不能再合併
    case sourcesChanged
}

// MARK: - Init

extension OrderMergeNotice {

    /// 由共用模組的通知建立
    ///
    /// 列出每個通知、沒有 `default`，共用模組新增通知時編譯失敗
    ///
    /// - Parameter notice: 共用模組的通知
    init(_ notice: SharedPresentation.ordermerge.OrderMergeNotice) {
        switch notice {
        case .LOAD_FAILED:
            self = .loadFailed

        case .SOURCES_CHANGED:
            self = .sourcesChanged
        }
    }
}

// MARK: - Computed Properties

extension OrderMergeNotice {

    /// 通知內文，說明不能繼續的原因
    var message: LocalizedStringResource {
        switch self {
        case .loadFailed:
            "orders.general.message.ordersLoadFailed"

        case .sourcesChanged:
            "orders.merge.message.ordersChangedElsewhere"
        }
    }
}
