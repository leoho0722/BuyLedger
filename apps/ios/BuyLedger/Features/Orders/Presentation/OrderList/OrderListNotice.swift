//
//  OrderListNotice.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單清單的狀態變更或刪除沒有完成時要告知使用者的事
enum OrderListNotice: Equatable, Sendable {

    /// 不能手動把訂單改成已合併
    case mergedStatusRejected

    /// 一筆訂單的狀態變更沒有儲存
    case statusUpdateFailed

    /// 批次的狀態變更沒有儲存
    case batchStatusUpdateFailed

    /// 訂單沒有刪除
    case deleteFailed

    /// 訂單已在別處合併，狀態變更沒有儲存
    case changedElsewhere

    /// 要修改的訂單都已在別處刪除
    case noLongerExists
}

// MARK: - Init

extension OrderListNotice {

    /// 由共用模組的通知建立
    ///
    /// 列出每個通知、沒有 `default`，共用模組新增通知時編譯失敗
    ///
    /// - Parameter notice: 共用模組的通知
    init(_ notice: SharedPresentation.orderlist.OrderListNotice) {
        switch notice {
        case .MERGED_STATUS_REJECTED:
            self = .mergedStatusRejected

        case .STATUS_UPDATE_FAILED:
            self = .statusUpdateFailed

        case .BATCH_STATUS_UPDATE_FAILED:
            self = .batchStatusUpdateFailed

        case .DELETE_FAILED:
            self = .deleteFailed

        case .CHANGED_ELSEWHERE:
            self = .changedElsewhere

        case .NO_LONGER_EXISTS:
            self = .noLongerExists
        }
    }
}

// MARK: - Computed Properties

extension OrderListNotice {

    /// 通知標題，每種原因相同
    var title: LocalizedStringResource {
        "orders.list.label.operationFailed"
    }

    /// 通知內文，說明哪個操作沒有完成
    var message: LocalizedStringResource {
        switch self {
        case .mergedStatusRejected, .statusUpdateFailed:
            "orders.general.message.orderStatusUpdateFailed"

        case .batchStatusUpdateFailed:
            "orders.general.message.batchStatusUpdateFailed"

        case .deleteFailed:
            "orders.general.message.orderDeletionFailed"

        case .changedElsewhere:
            "orders.general.message.orderChangedElsewhere"

        case .noLongerExists:
            "orders.general.message.orderNoLongerExists"
        }
    }
}
