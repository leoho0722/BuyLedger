//
//  RestrictedCall.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation

/// 只能在組裝的位置建立或取用的元件
struct RestrictedCall: Sendable {

    // MARK: - Properties

    /// 型別或函式的名稱
    let name: String

    /// 可以出現的檔案，依路徑排序，每次呼叫列出一次
    let paths: [String]
}

// MARK: - Internal Method

extension RestrictedCall {

    /// 呼叫這個型別的建構式或函式的檔案；找不到只寫 `.init(` 而型別標註在別處的建構
    ///
    /// - Parameter sources: 以相對路徑為鍵、去掉註解與字串的原始碼
    /// - Returns: 依路徑排序的檔案，每次呼叫列出一次
    /// - Throws: 規則無法編譯時丟出錯誤
    func findPaths(in sources: [String: String]) throws -> [String] {
        // 參數只有一個 closure 時沒有小括號；宣告與回傳型別後面也接大括號，所以要排除
        let declaration = "(?:func|extension|class|struct|enum|actor)\\s+|->\\s*"
        let call = try Regex(
            "(?:^|[^A-Za-z0-9_])(\(declaration))?\(name)(?:\\.init)?\\s*[({]",
            as: (Substring, Substring?).self
        )
        return sources
            // 先以名稱篩選，不含名稱的檔案不可能有呼叫
            .filter { $0.value.contains(name) }
            .flatMap { path, source in
                source.matches(of: call)
                    .filter { $0.output.1 == nil }
                    .map { _ in path }
            }
            .sorted()
    }
}
