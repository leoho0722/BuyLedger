//
//  OrderDetailNotice.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單詳情的狀態變更或刪除沒有完成時要告知使用者的事
enum OrderDetailNotice: Equatable, Sendable {

    /// 狀態變更沒有儲存
    case statusUpdateFailed

    /// 訂單沒有刪除
    case deleteFailed

    /// 訂單已在別處改過，狀態變更沒有儲存，畫面是目前的內容
    case changedElsewhere

    /// 訂單已在別處刪除，狀態變更沒有儲存
    case removedElsewhere

    /// 不能手動把訂單改成已合併
    case mergedStatusRejected
}

// MARK: - Init

extension OrderDetailNotice {

    /// 由共用模組的通知建立
    ///
    /// 列出每個通知、沒有 `default`，共用模組新增通知時編譯失敗
    ///
    /// - Parameter notice: 共用模組的通知
    init(_ notice: SharedPresentation.orderdetail.OrderDetailNotice) {
        switch notice {
        case .STATUS_UPDATE_FAILED:
            self = .statusUpdateFailed

        case .DELETE_FAILED:
            self = .deleteFailed

        case .CHANGED_ELSEWHERE:
            self = .changedElsewhere

        case .REMOVED_ELSEWHERE:
            self = .removedElsewhere

        case .MERGED_STATUS_REJECTED:
            self = .mergedStatusRejected
        }
    }
}

// MARK: - Computed Properties

extension OrderDetailNotice {

    /// 通知標題，每種原因相同
    var title: LocalizedStringResource {
        "orders.list.label.operationFailed"
    }

    /// 通知內文，說明哪個操作沒有完成
    var message: LocalizedStringResource {
        switch self {
        case .mergedStatusRejected, .statusUpdateFailed:
            "orders.general.message.orderStatusUpdateFailed"

        case .deleteFailed:
            "orders.general.message.orderDeletionFailed"

        case .changedElsewhere:
            "orders.general.message.orderChangedElsewhere"

        case .removedElsewhere:
            "orders.general.message.orderNoLongerExists"
        }
    }
}
