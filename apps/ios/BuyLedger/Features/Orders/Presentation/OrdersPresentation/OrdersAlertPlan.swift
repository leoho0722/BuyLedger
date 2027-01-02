//
//  OrdersAlertPlan.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 這一刻要呈現的確認框與通知，由清單與詳情的共用 Store 與 sheet 的呈現決定
///
/// 同一時間最多只有一項：sheet 還在畫面上時都等待，確認框優先，詳情的通知先於清單的通知
enum OrdersAlertPlan: Equatable, Sendable {

    /// 沒有要呈現的內容
    case empty

    /// 要使用者決定的事
    ///
    /// - Parameter confirmation: 要確認的操作
    case confirming(OrdersConfirmation)

    /// 目前詳情要告知使用者的事
    ///
    /// - Parameter notice: 要告知的事
    case notifyingFromDetail(OrderDetailNotice)

    /// 已經關閉的詳情要告知使用者的事
    ///
    /// - Parameter notice: 要告知的事
    case notifyingFromClosedDetail(OrderDetailNotice)

    /// 清單要告知使用者的事
    ///
    /// - Parameter notice: 要告知的事
    case notifyingFromList(OrderListNotice)
}

// MARK: - Init

extension OrdersAlertPlan {

    /// 依目前的呈現與狀態決定
    ///
    /// - Parameters:
    ///   - isOccupiedBySheet: 是否有 sheet 呈現中、關閉中或等待呈現
    ///   - list: 清單的畫面值
    ///   - detail: 詳情的畫面值；沒有開啟詳情時為 `nil`
    ///   - closedDetailNotice: 已經關閉的詳情要告知使用者的事
    init(
        isOccupiedBySheet: Bool,
        list: OrderListViewState,
        detail: OrderDetailViewState?,
        closedDetailNotice: OrderDetailNotice?
    ) {
        if isOccupiedBySheet {
            self = .empty
        } else if let deletion = list.deleteConfirmation {
            self = .confirming(.listDeletion(deletion))
        } else if let message = detail?.deletionMessage {
            self = .confirming(.detailDeletion(message: message))
        } else if list.isAISummaryDisabledAlertPresented {
            self = .confirming(.aiSummaryDisabled)
        } else if let notice = detail?.notice {
            self = .notifyingFromDetail(notice)
        } else if let closedDetailNotice {
            self = .notifyingFromClosedDetail(closedDetailNotice)
        } else if let notice = list.notice {
            self = .notifyingFromList(notice)
        } else {
            self = .empty
        }
    }
}

// MARK: - Computed Properties

extension OrdersAlertPlan {

    /// 要使用者決定的事；目前不是確認框時為 `nil`
    var confirmation: OrdersConfirmation? {
        guard case .confirming(let confirmation) = self else {
            return nil
        }
        return confirmation
    }

    /// 目前詳情要告知使用者的事；目前不是這種通知時為 `nil`
    var detailNotice: OrderDetailNotice? {
        guard case .notifyingFromDetail(let notice) = self else {
            return nil
        }
        return notice
    }

    /// 已經關閉的詳情要告知使用者的事；目前不是這種通知時為 `nil`
    var closedDetailNotice: OrderDetailNotice? {
        guard case .notifyingFromClosedDetail(let notice) = self else {
            return nil
        }
        return notice
    }

    /// 清單要告知使用者的事；目前不是這種通知時為 `nil`
    var listNotice: OrderListNotice? {
        guard case .notifyingFromList(let notice) = self else {
            return nil
        }
        return notice
    }
}
