//
//  CampaignFormProblem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 開團表單沒有存成功，或最新內容沒有載入的原因
enum CampaignFormProblem: Equatable, Sendable {

    /// 寫入失敗，可以再試一次
    case saveFailed

    /// 開團已在別處修改，要載入最新內容才能繼續編輯
    case changedElsewhere

    /// 開團已在別處刪除，只能關閉表單
    case removedElsewhere

    /// 開團已在別處修改，而且最新內容沒有載入成功
    case reloadFailed
}

// MARK: - Init

extension CampaignFormProblem {

    /// 由共用模組的原因建立
    ///
    /// 列出每個原因、沒有 `default`，共用模組新增原因時編譯失敗
    ///
    /// - Parameter problem: 共用模組的原因
    init(_ problem: SharedPresentation.campaigns.CampaignFormProblem) {
        switch problem {
        case .SAVE_FAILED:
            self = .saveFailed

        case .CHANGED_ELSEWHERE:
            self = .changedElsewhere

        case .REMOVED_ELSEWHERE:
            self = .removedElsewhere

        case .RELOAD_FAILED:
            self = .reloadFailed
        }
    }
}

// MARK: - Computed Properties

extension CampaignFormProblem {

    /// 表單上說明原因的文字
    var message: LocalizedStringResource {
        switch self {
        case .saveFailed:
            "campaigns.general.message.campaignSaveFailed"

        case .changedElsewhere:
            "common.general.message.contentChangedElsewhere"

        case .removedElsewhere:
            "common.general.message.contentRemovedElsewhere"

        case .reloadFailed:
            "common.general.message.latestContentNotLoaded"
        }
    }
}

// MARK: - Internal Method

extension CampaignFormProblem {

    /// 表單捲動與朗讀用的說明
    ///
    /// - Parameter locale: App 語言的 `locale`
    /// - Returns: 原因與解析好的文字
    func notice(locale: Locale) -> BLFormProblemNotice {
        let reason: BLFormProblemNotice.Reason
        switch self {
        case .saveFailed:
            reason = .saveFailed

        case .changedElsewhere:
            reason = .changedElsewhere

        case .removedElsewhere:
            reason = .removedElsewhere

        case .reloadFailed:
            reason = .reloadFailed
        }
        return BLFormProblemNotice(
            reason: reason,
            message: AppLanguage(locale: locale).resolve(message)
        )
    }
}
