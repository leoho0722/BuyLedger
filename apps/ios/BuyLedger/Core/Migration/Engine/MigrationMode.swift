//
//  MigrationMode.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 遷移目前所處的階段
enum MigrationMode: Equatable, Sendable {

    /// 還沒匯入
    case notImported

    /// 正在匯入
    case importing

    /// 已經以共用資料庫為主
    case sharedPrimary

    /// 無法繼續，需要處理
    ///
    /// - Parameter reason: 無法繼續的原因
    case needsAttention(MigrationAttentionReason)

    // MARK: - Properties

    /// 匯入連續失敗達到這個次數後不再自動嘗試
    static let maximumConsecutiveFailures = 3

    /// 匯入連續這麼多次沒有結束後不再自動執行；使用者自己關閉 App 也會算一次，因此比連續失敗寬鬆
    static let maximumUnfinishedImports = 5

    /// 移開保留的共用資料庫達到這個數量後不再自動移開
    static let maximumMovedAsideCopies = 3
}

// MARK: - Computed Properties

extension MigrationMode {

    /// 狀態頁顯示的模式名稱
    var title: LocalizedStringResource {
        switch self {
        case .notImported:
            "settings.migration.label.notStarted"

        case .importing:
            "settings.migration.label.inProgress"

        case .sharedPrimary:
            "settings.migration.label.completed"

        case .needsAttention:
            "settings.migration.label.needsAttention"
        }
    }

    /// 無法繼續的原因，其他模式為 `nil`
    var attentionReason: MigrationAttentionReason? {
        guard case .needsAttention(let reason) = self else {
            return nil
        }
        return reason
    }
}
