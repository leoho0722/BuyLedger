//
//  MigrationModeStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 遷移模式對應的視覺語意
enum MigrationModeStyle {}

// MARK: - Internal Method

extension MigrationModeStyle {

    /// 取得遷移模式對應的 ``BLTone``
    ///
    /// - Parameter mode: 遷移模式
    /// - Returns: 狀態膠囊使用的語意色調
    static func tone(for mode: MigrationMode) -> BLTone {
        switch mode {
        case .notImported:
            .neutral

        case .importing, .comparing:
            .informative

        case .imported, .sharedPrimary:
            .success

        case .needsAttention:
            .warning
        }
    }
}
