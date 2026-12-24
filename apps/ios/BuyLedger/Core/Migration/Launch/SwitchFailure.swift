//
//  SwitchFailure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 沒有切換到共用資料庫的原因，這時維持以 SwiftData 為主
enum SwitchFailure: Error, Equatable, Sendable {

    /// 沒有開始匯入，或匯入沒有完成
    ///
    /// - Parameter reason: 狀態頁顯示的原因
    case importNotCompleted(MigrationAttentionReason)

    /// 讀不出 SwiftData
    case legacyStoreUnreadable

    /// SwiftData 沒有訂單，共用資料庫卻有
    case legacyStoreEmpty

    /// 重建之後資料仍然不同，或來源和上次中止時相同而不再重建
    case notEqual

    /// 資料相同，但金額合計或讀取的結果不同
    case resultsNotEqual

    /// 比對的結果寫不進共用資料庫
    case comparisonNotRecorded

    /// 幣別快取沒有複製到共用資料庫
    case currencyCacheNotCopied

    /// 狀態檔寫不進去
    case stateFileNotWritten
}

// MARK: - Computed Properties

extension SwitchFailure {

    /// 記在問題紀錄與遙測的代碼，不含個人內容
    var code: String {
        switch self {
        case .importNotCompleted:
            "importNotCompleted"

        case .legacyStoreUnreadable:
            "legacyStoreUnreadable"

        case .legacyStoreEmpty:
            "legacyStoreEmpty"

        case .notEqual:
            "notEqual"

        case .resultsNotEqual:
            "resultsNotEqual"

        case .comparisonNotRecorded:
            "comparisonNotRecorded"

        case .currencyCacheNotCopied:
            "currencyCacheNotCopied"

        case .stateFileNotWritten:
            "stateFileNotWritten"
        }
    }

    /// 狀態頁顯示的原因
    var attentionReason: MigrationAttentionReason {
        switch self {
        case .importNotCompleted(let reason):
            reason

        case .legacyStoreUnreadable:
            .legacyStoreUnavailable

        case .legacyStoreEmpty:
            .legacyStoreEmpty

        case .notEqual, .resultsNotEqual, .currencyCacheNotCopied:
            .switchAborted

        case .comparisonNotRecorded:
            .sharedDatabaseUnreadable

        case .stateFileNotWritten:
            .stateFileUnavailable
        }
    }
}
