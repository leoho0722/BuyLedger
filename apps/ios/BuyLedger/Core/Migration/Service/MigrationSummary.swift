//
//  MigrationSummary.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 一件遷移工作結束後送出裝置的摘要，不含使用者輸入的內容、編號與金額
enum MigrationSummary: Equatable, Sendable {

    /// 把 SwiftData 匯入共用資料庫
    ///
    /// - Parameter summary: 匯入的摘要
    case imported(MigrationImportSummary)

    /// 比對兩個資料庫
    ///
    /// - Parameter summary: 比對的摘要
    case compared(MigrationComparisonSummary)

    /// 把共用資料庫的資料寫回 SwiftData
    ///
    /// - Parameter summary: 寫回的摘要
    case landed(MigrationLandingSummary)

    /// 以共用資料庫為主時的比對，以及它引起的對齊
    ///
    /// - Parameter summary: 比對與對齊的摘要
    case aligned(MigrationAlignmentSummary)

    /// 改以共用資料庫為主
    ///
    /// - Parameter summary: 切換的摘要
    case switched(MigrationSwitchSummary)
}

// MARK: - Computed Properties

extension MigrationSummary {

    /// 遙測分組使用的名稱，由工作與結果組成
    var groupName: String {
        switch self {
        case .imported(let summary):
            "LegacyImport.\(summary.outcome.rawValue)"

        case .compared(let summary):
            "ShadowComparison.\(summary.outcome.rawValue)"

        case .landed(let summary):
            "Landing.\(summary.outcome.rawValue)"

        case .aligned(let summary):
            "PrimaryComparison.\(summary.outcomeCode)"

        case .switched(let summary):
            "PrimarySwitch.\(summary.outcomeCode)"
        }
    }

    /// 遙測使用的鍵與值
    var telemetryValues: [String: String] {
        switch self {
        case .imported(let summary):
            summary.telemetryValues

        case .compared(let summary):
            summary.telemetryValues

        case .landed(let summary):
            summary.telemetryValues

        case .aligned(let summary):
            summary.telemetryValues

        case .switched(let summary):
            summary.telemetryValues
        }
    }
}
