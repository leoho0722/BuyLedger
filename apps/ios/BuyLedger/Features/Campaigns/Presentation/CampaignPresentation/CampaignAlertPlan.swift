//
//  CampaignAlertPlan.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 這一刻要呈現的確認框與通知，由兩個共用 Store 的狀態與表單的呈現決定
///
/// 同一時間最多只有一項：表單呈現中或正在關閉時都等待，確認框優先，詳情的通知先於清單的通知
enum CampaignAlertPlan: Equatable, Sendable {

    /// 沒有要呈現的內容
    case empty

    /// 要使用者確認的操作
    ///
    /// - Parameter confirmation: 要確認的操作
    case confirming(CampaignConfirmation)

    /// 詳情要告知使用者的事
    ///
    /// - Parameter notice: 要告知的事
    case notifyingFromDetail(CampaignNotice)

    /// 清單要告知使用者的事
    ///
    /// - Parameter notice: 要告知的事
    case notifyingFromList(CampaignNotice)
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
        if isOccupiedByForm {
            self = .empty
        } else if let confirmation = list.confirmation ?? detail?.confirmation {
            self = .confirming(confirmation)
        } else if let notice = detail?.notice {
            self = .notifyingFromDetail(notice)
        } else if let notice = list.notice {
            self = .notifyingFromList(notice)
        } else {
            self = .empty
        }
    }
}

// MARK: - Computed Properties

extension CampaignAlertPlan {

    /// 要使用者確認的操作；目前不是確認框時為 `nil`
    var confirmation: CampaignConfirmation? {
        guard case .confirming(let confirmation) = self else {
            return nil
        }
        return confirmation
    }

    /// 詳情要告知使用者的事；目前不是這種通知時為 `nil`
    var detailNotice: CampaignNotice? {
        guard case .notifyingFromDetail(let notice) = self else {
            return nil
        }
        return notice
    }

    /// 清單要告知使用者的事；目前不是這種通知時為 `nil`
    var listNotice: CampaignNotice? {
        guard case .notifyingFromList(let notice) = self else {
            return nil
        }
        return notice
    }
}
