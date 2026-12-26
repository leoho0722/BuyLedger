//
//  CampaignAlertPlan.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 這一刻要呈現的確認框與通知，由兩個共用 Store 的狀態與表單的呈現決定
///
/// 同一時間最多只有一項：表單呈現中或正在關閉時都等待，確認框優先，詳情的通知先於清單的通知
struct CampaignAlertPlan: Equatable, Sendable {

    // MARK: - Properties

    /// 要使用者確認的操作
    let confirmation: CampaignConfirmation?

    /// 詳情要告知使用者的事
    let detailNotice: CampaignNotice?

    /// 清單要告知使用者的事
    let listNotice: CampaignNotice?
}

// MARK: - Init

extension CampaignAlertPlan {

    /// 依目前的呈現與狀態決定
    ///
    /// - Parameters:
    ///   - isOccupiedByForm: 表單是否呈現中或正在關閉
    ///   - list: 清單的畫面值
    ///   - detail: 詳情的畫面值；沒有開啟詳情時為 `nil`
    init(isOccupiedByForm: Bool, list: CampaignListViewState, detail: CampaignDetailViewState?) {
        guard !isOccupiedByForm else {
            self = .empty
            return
        }
        if let confirmation = list.confirmation ?? detail?.confirmation {
            self.init(confirmation: confirmation, detailNotice: nil, listNotice: nil)
            return
        }
        if let notice = detail?.notice {
            self.init(confirmation: nil, detailNotice: notice, listNotice: nil)
            return
        }
        self.init(confirmation: nil, detailNotice: nil, listNotice: list.notice)
    }
}

// MARK: - Computed Properties

extension CampaignAlertPlan {

    /// 沒有要呈現的內容
    static var empty: Self {
        Self(confirmation: nil, detailNotice: nil, listNotice: nil)
    }
}
