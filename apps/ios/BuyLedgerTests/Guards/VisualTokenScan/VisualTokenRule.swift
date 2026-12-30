//
//  VisualTokenRule.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 畫面不可以寫死的視覺數值，一律改用 LeoKit 或 App 設計系統的 token
struct VisualTokenRule: Equatable, Sendable {

    // MARK: - Properties

    /// 由分量建立顏色
    static let color = VisualTokenRule(
        name: "顏色",
        pattern: identifierStart
            + #"((?:UI)?Color(?:\.init)?\(\s*"#
            + #"(?:(?:red|displayP3Red|hue|white|blHex)\s*:|\.(?:sRGB|displayP3)))"#
    )

    /// 以數字指定系統字型的大小
    static let fontSize = VisualTokenRule(
        name: "字級",
        pattern: #"(\.(?:system\(\s*|custom\([^()]*)[sS]ize\s*:\s*"# + number + ")"
    )

    /// 以數字指定內距，包括列與捲動內容的邊界
    static let padding = VisualTokenRule(
        name: "內距",
        pattern: #"(\.(?:padding|safeAreaPadding|contentMargins|listRowInsets)\(\s*"#
            + #"(?:(?:\[[^\]]*\]|[^,()\[\]]*)\s*,\s*)?"# + number
            + #"|EdgeInsets\([^()]*?(?:top|leading|bottom|trailing)\s*:\s*"# + number + ")"
    )

    /// 以數字指定間距，包括 0
    static let spacing = VisualTokenRule(
        name: "間距",
        pattern: identifierStart
            + #"((?:\w*[sS]pacing(?:\s*:|\()|Spacer\(\s*minLength\s*:)\s*"# + number + ")"
    )

    /// 以數字指定圓角
    static let cornerRadius = VisualTokenRule(
        name: "圓角",
        pattern: identifierStart
            + #"((?:cornerRadius|(?:top|bottom)(?:Leading|Trailing)Radius)"#
            + #"(?:\(|\s*:)\s*"# + number + ")"
    )

    /// 掃描時套用的全部規則
    static let all = [color, fontSize, padding, spacing, cornerRadius]

    /// 識別字的前方邊界，讓成員存取 (如 `content.cornerRadius(8)`) 也比對得到
    private static let identifierStart = "(?:^|[^A-Za-z0-9_])"

    /// 參數中寫死的數字：直接指定、預設值、條件式的任一個值，或和 token 相加減
    ///
    /// 和數字相乘、相除是依元件尺寸等比縮放，不算寫死；條件裡用來比較的數字也不算
    private static let number: String = #"(?:[A-Z]\w*\??\s*=\s*)?"#
        + "(?:" + expression(excluding: "") + #"(?=\?))?"#
        + "(?:" + expression(excluding: "=<>!") + #"[?:+\-]\s*)?"#
        + #"(?:CGFloat\(\s*)?-?\d(?![^,()\[\]{}\n?:]*[=<>!])"#

    /// 違規訊息顯示的規則名稱
    let name: String

    /// 比對違規寫法的正規表示式，第一個擷取群組是違規的部分，參數可以跨行
    let pattern: String
}

// MARK: - CustomStringConvertible

extension VisualTokenRule: CustomStringConvertible {

    /// 參數化測試顯示的規則名稱
    var description: String {
        name
    }
}

// MARK: - Private Method

private extension VisualTokenRule {

    /// 同一個參數裡的一段運算式，換行只在下一行接著運算子時繼續
    ///
    /// - Parameter characters: 另外不可以出現的字元
    /// - Returns: 比對這段運算式的正規表示式
    static func expression(excluding characters: String) -> String {
        #"(?:[^,()\[\]{}\n"# + characters + #"]|\n\s*(?=[?:+\-]))*"#
    }
}
