//
//  Decimal+TestLiteral.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

// MARK: - Internal Method

extension Decimal {

    /// 以十進位字串建立測試用的 `Decimal`，避免浮點字面值的誤差
    ///
    /// - Parameters:
    ///   - text: 以 `.` 為小數點的十進位字串
    ///   - fileID: 呼叫端的檔案識別碼，無法解析時記錄測試問題的位置
    ///   - filePath: 呼叫端的檔案路徑
    ///   - line: 呼叫端的行號
    ///   - column: 呼叫端的欄號
    /// - Returns: 解析後的 `Decimal`；無法解析時記錄測試問題並回傳 `0`
    /// - Note: 位置以內建字面值傳入，不用 `#_sourceLocation`：預設引數的 macro 在呼叫端展開，
    ///   沒有 `import Testing` 的 fixture 與 TestSupport 會找不到它
    static func literal(
        _ text: String,
        fileID: String = #fileID,
        filePath: String = #filePath,
        line: Int = #line,
        column: Int = #column
    ) -> Decimal {
        guard let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) else {
            let sourceLocation = SourceLocation(
                fileID: fileID,
                filePath: filePath,
                line: line,
                column: column
            )
            Issue.record("無法解析的 Decimal 字面值：\(text)", sourceLocation: sourceLocation)
            return 0
        }
        return value
    }
}
