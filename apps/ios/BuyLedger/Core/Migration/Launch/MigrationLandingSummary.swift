//
//  MigrationLandingSummary.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 一次落地 (把共用資料庫的資料寫回 SwiftData) 送出裝置的摘要，不含使用者輸入的內容與編號
struct MigrationLandingSummary: Equatable, Sendable {

    // MARK: - Properties

    /// 落地的結果
    let outcome: Outcome

    /// 改動 SwiftData 的筆數；中途失敗時不包含沒有做完的那一次更新
    let counts: ReverseAlignment.Counts

    /// 落地花的時間，單位是整秒
    let durationSeconds: Int
}

// MARK: - Nested Types

extension MigrationLandingSummary {

    /// 落地的結果，原始值用在遙測
    enum Outcome: String, Sendable {

        /// 兩邊相同，已經改回以 SwiftData 為主
        case completed

        /// 共用資料庫的內容不能當成準則，沒有寫回
        case refused

        /// 寫回兩次之後，兩邊的內容仍然不同
        case notEqual

        /// 有照片在兩個資料庫都找不到
        case photosMissing

        /// 讀取、備份或寫入失敗
        case failed
    }
}

// MARK: - Init

extension MigrationLandingSummary {

    /// 由落地的結果整理；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - reason: 沒有完成的原因，完成時為 `nil`
    ///   - counts: 改動 SwiftData 的筆數
    ///   - duration: 落地花的秒數
    init(reason: LaunchBlockReason?, counts: ReverseAlignment.Counts, duration: TimeInterval) {
        self.init(
            outcome: Outcome(reason),
            counts: counts,
            durationSeconds: duration.elapsedWholeSeconds
        )
    }
}

private extension MigrationLandingSummary.Outcome {

    /// 由阻擋主內容的原因轉換，缺少照片的訂單編號不會留下
    ///
    /// - Parameter reason: 沒有完成的原因，完成時為 `nil`
    init(_ reason: LaunchBlockReason?) {
        switch reason {
        case nil:
            self = .completed

        case .landingFailed(.notEqual, _):
            self = .notEqual

        case .landingFailed(.photosMissing, _):
            self = .photosMissing

        case .landingFailed(.failed, _), .landingFailed(.interrupted, _):
            self = .failed

        case .newerState, .stateFileUnavailable, .insufficientSpace, .sharedUnavailable,
             .legacyStoreEmpty, .switchAborted:
            self = .refused
        }
    }
}

// MARK: - Computed Properties

extension MigrationLandingSummary {

    /// 遙測使用的鍵與值
    var telemetryValues: [String: String] {
        [
            "outcome": outcome.rawValue,
            "inserted": String(counts.insertedCount),
            "updated": String(counts.updatedCount),
            "removed": String(counts.removedCount),
            "durationSeconds": String(durationSeconds),
        ]
    }
}
