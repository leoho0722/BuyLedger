//
//  LookupNotice.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 主檔管理畫面沒有表單可以顯示原因的失敗
enum LookupNotice: Equatable, Sendable {

    /// 刪除失敗
    case deleteFailed

    /// 讀不到目前的內容，沒有開啟編輯表單
    case openFailed

    /// 要編輯的項目已經刪除或改名，沒有開啟編輯表單
    case removedElsewhere
}

// MARK: - Init

extension LookupNotice {

    /// 由共用模組的通知建立
    ///
    /// 列出每個通知、沒有 `default`，共用模組新增通知時編譯失敗
    ///
    /// - Parameter notice: 共用模組的通知
    init(_ notice: SharedPresentation.lookups.LookupNotice) {
        switch notice {
        case .DELETE_FAILED:
            self = .deleteFailed

        case .OPEN_FAILED:
            self = .openFailed

        case .REMOVED_ELSEWHERE:
            self = .removedElsewhere
        }
    }
}

// MARK: - Computed Properties

extension LookupNotice {

    /// 通知的內文
    var message: LocalizedStringResource {
        switch self {
        case .deleteFailed:
            "orders.lookup.message.itemDeletionFailed"

        case .openFailed:
            "common.general.message.contentNotOpened"

        case .removedElsewhere:
            "common.general.message.itemAlreadyRemoved"
        }
    }
}
