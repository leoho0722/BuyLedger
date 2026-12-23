//
//  ParityInputRules.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

@testable import BuyLedger

/// 案例輸入的規則：數字的位數上限，以及不受語系影響的名稱
///
/// - Note: 位數有上限，加減乘的結果就遠小於 `Decimal` 的 38 位有效數字，兩個平台才會逐位相同
/// - Note: 備註要涵蓋去頭尾空白的字元，所以另外容許全形空白 (U+3000)；名稱只用英數與半形空格
enum ParityInputRules {

    // MARK: - Properties

    /// 小數最多幾位
    static let maxFractionDigits = 5

    /// 整數最多幾位
    static let maxIntegerDigits = 12

    /// 內容不是名稱的欄位，只要求是 ASCII
    static let identifierKeys: Set<String> = [
        "id",
        "mergedSourceIDs",
        "notes",
        "photos",
        "timeZone",
    ]

    /// 除了 ASCII，還容許全形空白 (U+3000) 的欄位，必須也在 `identifierKeys` 內
    static let ideographicSpaceKeys: Set<String> = [
        "notes",
    ]
}

// MARK: - Internal Method

extension ParityInputRules {

    /// 列出一個案例輸入違反的規則
    ///
    /// - Parameters:
    ///   - input: 案例輸入
    ///   - allowsAnyText: 是否只檢查數字，不限制文字的內容
    /// - Returns: 每一項違反的說明，沒有違反時為空陣列
    static func violations(in input: ParityJSON, allowsAnyText: Bool = false) -> [String] {
        var names: Set<String> = []
        var violations: [String] = []
        for leaf in stringLeaves(in: input, key: "") {
            // 失敗可忽略，因為不是數字的字串改依名稱的規則檢查
            if let decimal = try? CanonicalDecimal(parsing: leaf.text) {
                if decimal.text != leaf.text {
                    violations.append("\(leaf.key)「\(leaf.text)」不是正規化寫法")
                }
                if decimal.fractionDigitCount > maxFractionDigits
                    || decimal.integerDigitCount > maxIntegerDigits {
                    violations.append("\(leaf.key)「\(leaf.text)」超過位數上限")
                }
            } else if allowsAnyText {
                continue
            } else if identifierKeys.contains(leaf.key) {
                let allowsIdeographicSpace = ideographicSpaceKeys.contains(leaf.key)
                let isAllowed = leaf.text.unicodeScalars.allSatisfy {
                    $0.isASCII || (allowsIdeographicSpace && $0 == "\u{3000}")
                }
                if !isAllowed {
                    let reason = allowsIdeographicSpace ? "ASCII 與全形空白以外" : "ASCII 以外"
                    violations.append("\(leaf.key)「\(leaf.text)」含 \(reason)的字元")
                }
            } else {
                if leaf.text.wholeMatch(of: /[A-Za-z0-9 ]*/) == nil {
                    violations.append("\(leaf.key)「\(leaf.text)」含英數與空白以外的字元")
                }
                names.insert(leaf.text)
            }
        }
        let namesByLowercase = Dictionary(grouping: names) { $0.lowercased() }
        for group in namesByLowercase.values where group.count > 1 {
            violations.append("只差大小寫的名稱：\(group.sorted().joined(separator: "、"))")
        }
        return violations.sorted()
    }
}

// MARK: - Private Method

private extension ParityInputRules {

    /// 收集節點底下的全部字串與所屬欄位
    ///
    /// - Parameters:
    ///   - node: 要走訪的節點
    ///   - key: 節點所屬的欄位名；陣列元素沿用陣列的欄位名
    /// - Returns: 欄位名與字串
    static func stringLeaves(in node: ParityJSON, key: String) -> [(key: String, text: String)] {
        switch node {
        case .string(let text):
            [(key: key, text: text)]

        case .array(let elements):
            elements.flatMap { stringLeaves(in: $0, key: key) }

        case .object(let fields):
            fields.flatMap { stringLeaves(in: $0.value, key: $0.key) }

        case .bool, .null, .number:
            []
        }
    }
}
