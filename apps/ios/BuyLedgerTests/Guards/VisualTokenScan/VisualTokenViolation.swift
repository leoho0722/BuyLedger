//
//  VisualTokenViolation.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

/// 一處寫死的視覺數值
struct VisualTokenViolation: Equatable, Sendable {

    // MARK: - Properties

    /// 相對於 `Features/` 的檔案路徑
    let file: String

    /// 所在的行號，自 1 起算
    let line: Int

    /// 違反的規則
    let rule: VisualTokenRule
}

// MARK: - CustomStringConvertible

extension VisualTokenViolation: CustomStringConvertible {

    /// 測試失敗時顯示的位置與規則
    var description: String {
        "\(file):\(line) \(rule.rawValue)"
    }
}
