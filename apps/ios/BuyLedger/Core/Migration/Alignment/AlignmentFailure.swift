//
//  AlignmentFailure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 以共用資料庫為主時，沒有讓 SwiftData 和它相同的原因；這時停止寫回，原始值用在遙測
enum AlignmentFailure: String, CaseIterable, Error, Sendable {

    /// 讀不出共用資料庫
    case sharedStoreUnreadable

    /// 共用資料庫沒有匯入完成的標記
    case importNotCompleted

    /// 共用資料庫沒有訂單，SwiftData 卻有
    case sharedOrdersMissing

    /// 讀不出 SwiftData
    case legacyStoreUnreadable

    /// 比對的差異寫不進共用資料庫，對齊之後就查不到
    case comparisonNotRecorded

    /// 空間放不下對齊之前的冷備份
    case insufficientSpace

    /// 對齊之前的冷備份沒有寫好
    case backupFailed

    /// 補回照片或改寫 SwiftData 失敗
    case notWritten

    /// 對齊兩次之後仍然不同
    case notEqual
}

// MARK: - Init

extension AlignmentFailure {

    /// 由不能以共用資料庫為準的原因轉換
    ///
    /// - Parameter refusal: 不能開始的原因
    init(_ refusal: ReverseAlignment.Refusal) {
        switch refusal {
        case .importNotCompleted:
            self = .importNotCompleted

        case .sharedOrdersMissing:
            self = .sharedOrdersMissing
        }
    }
}

// MARK: - Computed Properties

extension AlignmentFailure {

    /// 狀態頁顯示的原因
    var attentionReason: MigrationAttentionReason {
        switch self {
        case .sharedStoreUnreadable, .importNotCompleted, .comparisonNotRecorded:
            .sharedDatabaseUnreadable

        case .legacyStoreUnreadable:
            .legacyStoreUnavailable

        case .insufficientSpace:
            .insufficientSpace

        case .sharedOrdersMissing, .backupFailed, .notWritten, .notEqual:
            .alignmentFailed
        }
    }
}
