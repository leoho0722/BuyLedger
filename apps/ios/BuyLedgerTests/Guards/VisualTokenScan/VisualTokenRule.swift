//
//  VisualTokenRule.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 畫面不可以寫死的視覺數值，一律改用 LeoKit 或 App 設計系統的 token
enum VisualTokenRule: CaseIterable, Sendable {

    /// 由分量建立顏色
    case color

    /// 以數字指定系統字型的大小
    case fontSize

    /// 以數字指定內距，包括列與捲動內容的邊界
    case padding

    /// 以數字指定間距，包括 0
    case spacing

    /// 以數字指定圓角
    case cornerRadius
}

// MARK: - Computed Properties

extension VisualTokenRule {

    /// 違規訊息顯示的規則名稱
    var name: String {
        switch self {
        case .color:
            return "顏色"

        case .fontSize:
            return "字級"

        case .padding:
            return "內距"

        case .spacing:
            return "間距"

        case .cornerRadius:
            return "圓角"
        }
    }

    /// 比對違規寫法的正規表示式，第一個擷取群組是違規的部分，參數可以跨行
    var pattern: String {
        switch self {
        case .color:
            return identifierStart
                + #"((?:UI)?Color(?:\.init)?\(\s*"#
                + #"(?:(?:red|displayP3Red|hue|white|blHex)\s*:|\.(?:sRGB|displayP3)))"#

        case .fontSize:
            return #"(\.(?:system\(\s*|custom\([^()]*)[sS]ize\s*:\s*"# + number + ")"

        case .padding:
            return #"(\.(?:padding|safeAreaPadding|contentMargins|listRowInsets)\(\s*"#
                + #"(?:(?:\[[^\]]*\]|[^,()\[\]]*)\s*,\s*)?"# + number
                + #"|EdgeInsets\([^()]*?(?:top|leading|bottom|trailing)\s*:\s*"# + number + ")"

        case .spacing:
            return identifierStart
                + #"((?:\w*[sS]pacing(?:\s*:|\()|Spacer\(\s*minLength\s*:)\s*"# + number + ")"

        case .cornerRadius:
            return identifierStart
                + #"((?:cornerRadius|(?:top|bottom)(?:Leading|Trailing)Radius)"#
                + #"(?:\(|\s*:)\s*"# + number + ")"
        }
    }
}

// MARK: - Private Method

private extension VisualTokenRule {

    /// 識別字的前方邊界，讓成員存取 (如 `content.cornerRadius(8)`) 也比對得到
    var identifierStart: String {
        "(?:^|[^A-Za-z0-9_])"
    }

    /// 參數中寫死的數字：直接指定、預設值、條件式的任一個值，或和 token 相加減
    ///
    /// 和數字相乘、相除是依元件尺寸等比縮放，不算寫死；條件裡用來比較的數字也不算
    ///
    /// - Note: 中間兩段先略過同一個參數裡的運算式，換行只在下一行接著運算子時繼續
    var number: String {
        #"(?:[A-Z]\w*\??\s*=\s*)?"#
            + #"(?:(?:[^,()\[\]{}\n]|\n\s*(?=[?:+\-]))*(?=\?))?"#
            + #"(?:(?:[^,()\[\]{}\n=<>!]|\n\s*(?=[?:+\-]))*[?:+\-]\s*)?"#
            + #"(?:CGFloat\(\s*)?-?\d(?![^,()\[\]{}\n?:]*[=<>!])"#
    }
}

// MARK: - CustomStringConvertible

extension VisualTokenRule: CustomStringConvertible {

    /// 參數化測試顯示的規則名稱
    var description: String {
        name
    }
}
