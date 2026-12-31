//
//  DesignSystemSourcePattern.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/5.
//

import Foundation

/// 設計系統守門要找出的寫法，`rawValue` 是比對用的正規表示式
enum DesignSystemSourcePattern: String {

    /// 規則一：資訊性文字直接使用系統次要色的寫法
    case secondaryColor = #"\bforegroundStyle\(\.secondary\)|\bforegroundColor\(\.secondary\)|\bColor\.secondary\b"#

    /// 規則二：直接使用系統強調色的寫法
    case accentColor = #"\bColor\.accentColor\b|(?<![\w)])\.accentColor\b"#

    /// 規則三：具名系統色相的直接使用
    case namedHueToken = #"(?<![\w)])\.(red|green|blue|orange|yellow|purple|pink|teal|indigo|mint|cyan|brown|gray)\b|\bColor\.(red|green|blue|orange|yellow|purple|pink|teal|indigo|mint|cyan|brown|gray)\b"#

    /// 規則四：系統取色介面的呼叫
    case systemColorAPI = #"(?<!\w)Color\(uiColor:|\bUIColor(?:\(|\.)"#

    /// 規則九：幣別名稱查表的呼叫
    case currencyLookup = #"\blocalizedString\s*\(\s*forCurrencyCode\b"#

    /// 規則十：以 `languageCode` 推導語言的寫法
    case languageDerivation = #"\blanguageCode\s*\?\s*\.\s*identifier"#

    /// 規則十一：尺寸分類的引用，掃描範圍與限制見 `DesignSystemSourceScanner.sizeClassViolations(in:)`
    case sizeClassReference = #"\b(?:horizontal|vertical)SizeClass\b"#

    /// 規則五：從原始分量建構色彩的寫法
    case rawConstruction = #"(?<!\w)Color\(blHex|(?<!\w)Color\(\s*\.sRGB|(?<!\w)Color\(\s*red:|(?<!\w)Color\(\s*hue:|(?<!\w)UIColor\(\s*red:"#

    /// 規則六：外觀環境依賴的宣告
    case colorSchemeDeclaration = #"@Environment\(\\\.colorScheme\)"#

    /// 規則七：十六進位顏色建構子，全庫零命中 (含宣告本身)
    case hexInitializer = #"init\(blHex|Color\(blHex"#

    /// 規則十二：`@ScaledMetric` 屬性宣告，第一組為 `private`／`fileprivate` 修飾、第二組為屬性名稱
    case scaledMetricDeclaration = #"@ScaledMetric(?:\([^)]*\))?\s+((?:private|fileprivate)\s+)?var\s+(\w+)"#

    /// 規則十二：以單一識別字為值的具名引數，第一組為引數標籤、第二組為識別字
    case labeledIdentifierArgument = #"\b(\w+):\s*(\w+)\b(?!\s*[.(])"#
}

// MARK: - Computed Properties

extension DesignSystemSourcePattern {

    /// 比對用的正規表示式，每次讀取都重新解析；規則文字無效時中止執行
    ///
    /// - Note: 規則文字固定寫在程式碼裡，無效代表程式碼錯誤，因此直接中止而不略過規則
    var expression: NSRegularExpression {
        do {
            return try NSRegularExpression(pattern: rawValue)
        } catch {
            preconditionFailure("設計系統掃描樣式無效：\(error.localizedDescription)")
        }
    }
}
