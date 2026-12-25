//
//  LookupFormProblem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 主檔表單沒有存成功、而且和業務規則無關的原因
enum LookupFormProblem: Equatable, Sendable {

    /// 寫入失敗，可以再試一次
    case saveFailed

    /// 項目已在別處修改，要載入最新內容才能繼續編輯
    case changedElsewhere

    /// 項目已在別處刪除，只能關閉表單
    case removedElsewhere

    /// 項目已在別處修改，而且最新內容沒有載入成功
    case reloadFailed
}

// MARK: - Init

extension LookupFormProblem {

    /// 由共用模組的原因建立
    ///
    /// 列出每個原因、沒有 `default`，共用模組新增原因時編譯失敗
    ///
    /// - Parameter problem: 共用模組的原因
    init(_ problem: SharedPresentation.lookups.LookupFormProblem) {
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

extension LookupFormProblem {

    /// 載入最新內容後是否可以繼續編輯
    var canLoadLatest: Bool {
        switch self {
        case .changedElsewhere, .reloadFailed:
            return true

        case .removedElsewhere, .saveFailed:
            return false
        }
    }
}

// MARK: - Internal Method

extension LookupFormProblem {

    /// 依原因顯示的說明文字
    ///
    /// - Parameter saveFailedMessage: 寫入失敗時顯示的文字，依表單的種類決定
    /// - Returns: 說明文字
    func message(saveFailedMessage: LocalizedStringResource) -> LocalizedStringResource {
        switch self {
        case .saveFailed:
            return saveFailedMessage

        case .changedElsewhere:
            return "common.general.message.contentChangedElsewhere"

        case .removedElsewhere:
            return "common.general.message.contentRemovedElsewhere"

        case .reloadFailed:
            return "common.general.message.latestContentNotLoaded"
        }
    }

    /// 表單捲動與朗讀用的說明
    ///
    /// - Parameters:
    ///   - saveFailedMessage: 寫入失敗時顯示的文字，依表單的種類決定
    ///   - locale: App 語言的 `locale`
    /// - Returns: 原因與解析好的文字
    func notice(
        saveFailedMessage: LocalizedStringResource,
        locale: Locale
    ) -> BLFormProblemNotice {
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
            message: AppLanguage.resolve(
                message(saveFailedMessage: saveFailedMessage),
                locale: locale
            )
        )
    }
}
