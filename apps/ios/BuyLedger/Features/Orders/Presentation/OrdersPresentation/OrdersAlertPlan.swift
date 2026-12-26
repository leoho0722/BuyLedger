//
//  OrdersAlertPlan.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 這一刻要呈現的確認框與通知，由清單與詳情的共用 Store 與 sheet 的呈現決定
///
/// 同一時間最多只有一項：sheet 還在畫面上時都等待，確認框優先，詳情的通知先於清單的通知
struct OrdersAlertPlan: Equatable, Sendable {

    // MARK: - Properties

    /// 要使用者決定的事
    let confirmation: OrdersConfirmation?

    /// 目前詳情要告知使用者的事
    let detailNotice: OrderDetailNotice?

    /// 已經關閉的詳情要告知使用者的事
    let closedDetailNotice: OrderDetailNotice?

    /// 清單要告知使用者的事
    let listNotice: OrderListNotice?

    // MARK: - Init

    /// 直接指定內容，沒有指定的都是沒有
    ///
    /// - Parameters:
    ///   - confirmation: 要使用者決定的事
    ///   - detailNotice: 目前詳情要告知使用者的事
    ///   - closedDetailNotice: 已經關閉的詳情要告知使用者的事
    ///   - listNotice: 清單要告知使用者的事
    init(
        confirmation: OrdersConfirmation? = nil,
        detailNotice: OrderDetailNotice? = nil,
        closedDetailNotice: OrderDetailNotice? = nil,
        listNotice: OrderListNotice? = nil
    ) {
        self.confirmation = confirmation
        self.detailNotice = detailNotice
        self.closedDetailNotice = closedDetailNotice
        self.listNotice = listNotice
    }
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
            self.init(confirmation: .listDeletion(deletion))
        } else if let message = detail?.deletionMessage {
            self.init(confirmation: .detailDeletion(message: message))
        } else if list.isAISummaryDisabledAlertPresented {
            self.init(confirmation: .aiSummaryDisabled)
        } else if let notice = detail?.notice {
            self.init(detailNotice: notice)
        } else if let closedDetailNotice {
            self.init(closedDetailNotice: closedDetailNotice)
        } else {
            self.init(listNotice: list.notice)
        }
    }
}

// MARK: - Computed Properties

extension OrdersAlertPlan {

    /// 沒有要呈現的內容
    static var empty: Self {
        Self()
    }
}
