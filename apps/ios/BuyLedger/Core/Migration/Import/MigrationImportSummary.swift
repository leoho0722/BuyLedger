//
//  MigrationImportSummary.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 一次匯入送出裝置的摘要，不含姓名、備註、金額、名稱與訂單編號
struct MigrationImportSummary: Equatable, Sendable {

    // MARK: - Properties

    /// 匯入的結果
    let outcome: LegacyImportOutcome

    /// 匯入花的時間，單位是整秒
    let durationSeconds: Int

    /// 讀出的每一種紀錄的筆數
    let recordCounts: [DatasetEntity: Int]

    /// 掃描到的每一種問題的數量
    let findingCounts: [LegacyLedgerFinding.Code: Int]

    /// App 版本
    let appVersion: String
}

// MARK: - Init

extension MigrationImportSummary {

    /// 由匯入結果整理；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - result: 匯入的結果
    ///   - duration: 匯入花的秒數
    ///   - appVersion: App 版本
    init(result: LegacyImportResult, duration: TimeInterval, appVersion: String) {
        self.init(
            outcome: result.outcome,
            durationSeconds: max(0, Int(duration.rounded())),  // 匯入期間系統時間可能往回調
            recordCounts: result.recordCounts,
            findingCounts: Dictionary(grouping: result.findings, by: \.code).mapValues(\.count),
            appVersion: appVersion
        )
    }
}

// MARK: - Computed Properties

extension MigrationImportSummary {

    /// 遙測使用的鍵與值
    var telemetryValues: [String: String] {
        var values = [
            "outcome": outcome.rawValue,
            "durationSeconds": String(durationSeconds),
            "appVersion": appVersion,
        ]
        for (entity, count) in recordCounts {
            values["records.\(entity.rawValue)"] = String(count)
        }
        for (code, count) in findingCounts {
            values["issues.\(code.rawValue)"] = String(count)
        }
        return values
    }
}
