//
//  MigrationModeStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import LeoKit

/// 遷移模式對應的視覺語意
enum MigrationModeStyle {}

// MARK: - Internal Method

extension MigrationModeStyle {

    /// 取得遷移模式對應的 `LKBadgeTone`
    ///
    /// - Parameter mode: 遷移模式
    /// - Returns: 狀態標記使用的語意色調
    static func tone(for mode: MigrationMode) -> LKBadgeTone {
        switch mode {
        case .notImported:
            .neutral

        case .importing, .comparing:
            .brand

        case .imported, .sharedPrimary:
            .success

        case .needsAttention:
            .warning
        }
    }
}
