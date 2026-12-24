//
//  MigrationSwitchSummary.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 一次切換送出裝置的摘要，不含 checksum、姓名、金額、名稱與訂單編號
struct MigrationSwitchSummary: Equatable, Sendable {

    // MARK: - Properties

    /// 沒有切換的原因，已經切換時為 `nil`
    let failure: SwitchFailure?

    /// 讀出的每一種紀錄的筆數；沒有做到比對時是空的
    let recordCounts: [DatasetEntity: Int]

    /// 切換花的時間，單位是整秒
    let durationSeconds: Int
}

// MARK: - Init

extension MigrationSwitchSummary {

    /// 由切換的結果整理；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - failure: 沒有切換的原因，已經切換時為 `nil`
    ///   - recordCounts: 讀出的每一種紀錄的筆數
    ///   - duration: 切換花的秒數
    init(failure: SwitchFailure?, recordCounts: [DatasetEntity: Int], duration: TimeInterval) {
        self.init(
            failure: failure,
            recordCounts: recordCounts,
            durationSeconds: duration.elapsedWholeSeconds
        )
    }
}

// MARK: - Computed Properties

extension MigrationSwitchSummary {

    /// 結果的代碼
    var outcomeCode: String {
        failure?.code ?? "switched"
    }

    /// 遙測使用的鍵與值
    var telemetryValues: [String: String] {
        var values = [
            "outcome": outcomeCode,
            "durationSeconds": String(durationSeconds),
        ]
        for (entity, count) in recordCounts {
            values["records.\(entity.rawValue)"] = String(count)
        }
        return values
    }
}
