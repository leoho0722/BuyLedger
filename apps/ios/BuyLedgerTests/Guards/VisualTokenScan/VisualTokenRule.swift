//
//  VisualTokenRule.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 畫面不可以寫死的視覺數值，一律改用 LeoKit 或 App 設計系統的 token
enum VisualTokenRule: String, CaseIterable, Sendable {

    /// 由分量建立顏色
    case color = "顏色"

    /// 以數字指定系統字型的大小
    case fontSize = "字級"

    /// 以數字指定內距
    case padding = "內距"

    /// 以數字指定間距，包括 0
    case spacing = "間距"

    /// 以數字指定圓角
    case cornerRadius = "圓角"
}

// MARK: - Computed Properties

extension VisualTokenRule {

    /// 比對違規寫法的正規表示式，參數可以跨行
    var pattern: String {
        switch self {
        case .color:
            #"\b(?:UI)?Color\(\s*(?:(?:red|hue|white|blHex)\s*:|\.(?:sRGB|displayP3))"#

        case .fontSize:
            #"\.system\(\s*size\s*:\s*-?[\d.]"#

        case .padding:
            #"\.padding\(\s*(?:(?:\.\w+|\[[^\]]*\])\s*,\s*)?-?[\d.]*\d"#

        case .spacing:
            #"\b\w*[sS]pacing\s*:\s*-?[\d.]*\d"#

        case .cornerRadius:
            #"\bcornerRadius(?:\(|\s*:)\s*-?[\d.]*\d"#
        }
    }
}
