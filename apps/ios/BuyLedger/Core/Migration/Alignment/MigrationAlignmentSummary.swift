//
//  MigrationAlignmentSummary.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 以共用資料庫為主時，一次比對與它引起的對齊送出裝置的摘要，不含使用者輸入的內容、編號與金額
struct MigrationAlignmentSummary: Equatable, Sendable {

    // MARK: - Properties

    /// 對齊之前的比對
    let comparison: MigrationComparisonSummary

    /// 改動 SwiftData 的筆數，沒有對齊時為 `nil`；中途失敗時不包含沒有做完的那一次
    let counts: ReverseAlignment.Counts?

    /// 有照片在兩個資料庫都找不到的訂單筆數
    let orderCountMissingPhotos: Int

    /// 沒有讓兩邊相同的原因，已經相同時為 `nil`
    let failure: AlignmentFailure?

    /// 比對與對齊花的時間，單位是整秒
    let durationSeconds: Int
}

// MARK: - Computed Properties

extension MigrationAlignmentSummary {

    /// 結果的代碼：失敗的原因、已經對齊，或不需要對齊時的比對結果
    var outcomeCode: String {
        if let failure {
            return failure.rawValue
        }
        return counts == nil ? comparison.outcome.rawValue : "aligned"
    }

    /// 遙測使用的鍵與值
    var telemetryValues: [String: String] {
        var values = comparison.telemetryValues
        values["alignment"] = outcomeCode
        if let counts {
            values["inserted"] = String(counts.insertedCount)
            values["updated"] = String(counts.updatedCount)
            values["removed"] = String(counts.removedCount)
        }
        values["ordersMissingPhotos"] = String(orderCountMissingPhotos)
        values["durationSeconds"] = String(durationSeconds)
        return values
    }
}
