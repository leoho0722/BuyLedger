//
//  MigrationComparisonSummary.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// 一次比對送出裝置的摘要，不含使用者輸入的內容、編號與金額
struct MigrationComparisonSummary: Equatable, Sendable {

    // MARK: - Properties

    /// 比對的結果
    let outcome: ComparisonOutcome

    /// SwiftData 每一種紀錄的筆數
    let recordCounts: [DatasetEntity: Int]

    /// 有差異的紀錄種類，依資料集的固定順序
    let differingEntities: [DatasetEntity]

    /// 影子期經過的整天數，還沒開始或讀不到共用資料庫時為 `nil`
    let shadowDays: Int?

    /// 影子期的統計，讀不到共用資料庫時為 `nil`
    let shadow: ShadowStatistics?

    /// 公式對照的統計，讀不到共用資料庫時為 `nil`
    let formula: FormulaCheckStatistics?
}

// MARK: - Init

extension MigrationComparisonSummary {

    /// 由比對的結果與目前的統計整理；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - result: 比對的結果
    ///   - recordCounts: SwiftData 每一種紀錄的筆數
    ///   - status: 比對與公式對照都記下之後的共用資料庫狀態，讀不到時為 `nil`
    ///   - date: 目前的時間
    init(
        result: LedgerComparisonResult,
        recordCounts: [DatasetEntity: Int],
        status: SharedLedgerStatus?,
        at date: Date
    ) {
        let entityNames = Set(result.issues.map(\.entity))
        self.init(
            outcome: result.outcome,
            recordCounts: recordCounts,
            differingEntities: DatasetEntity.allCases.filter { entityNames.contains($0.rawValue) },
            shadowDays: status?.shadow.elapsedDays(at: date),
            shadow: status?.shadow,
            formula: status?.formula
        )
    }
}

// MARK: - Computed Properties

extension MigrationComparisonSummary {

    /// 遙測使用的鍵與值，沒有的項目不列出
    var telemetryValues: [String: String] {
        var values = ["outcome": outcome.rawValue]
        for (entity, count) in recordCounts {
            values["records.\(entity.rawValue)"] = String(count)
        }
        if !differingEntities.isEmpty {
            values["differingEntities"] = differingEntities.map(\.rawValue).joined(separator: ",")
        }
        values["shadowDays"] = shadowDays.map { String($0) }
        if let shadow {
            values["writes"] = String(shadow.writeCount)
            values["comparisons"] = String(shadow.checkCount)
            values["mismatches"] = String(shadow.mismatchCount)
            values["lostQueues"] = String(shadow.queueLostCount)
        }
        if let formula {
            values["formulaChecks"] = String(formula.checkCount)
            values["formulaMismatches"] = String(formula.mismatchCount)
        }
        return values
    }
}
