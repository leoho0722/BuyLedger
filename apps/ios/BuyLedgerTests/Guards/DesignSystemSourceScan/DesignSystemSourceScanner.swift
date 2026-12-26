//
//  DesignSystemSourceScanner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/5.
//

import Foundation

/// 掃描設計系統規則、來源檔案與行級豁免
enum DesignSystemSourceScanner {}

// MARK: - Nested Types

extension DesignSystemSourceScanner {

    /// 一列來源掃描情境，預期行號由測試資料獨立指定
    struct SourceScanCase: Sendable {

        /// 包含待辨識引用或應略過內容的原始碼片段
        let source: String

        /// 該片段應回報的違規行號，空陣列表示應通過掃描
        let expectedLineNumbers: [Int]
    }

    /// 掃描命中的違規位置
    struct Violation {

        /// 相對於掃描根目錄的檔案路徑
        let file: String

        /// 命中所在的行號 (從 1 起算)
        let line: Int
    }

    /// 具名豁免標記的命中，含其理由文字
    struct ExemptionMarker {

        /// 標記所在位置
        let violation: Violation

        /// 標記冒號後的理由文字 (已去除頭尾空白)；為空字串表示未附理由
        let reason: String
    }
}

// MARK: - Computed Properties

extension DesignSystemSourceScanner {

    /// 受掃描的產品程式碼目錄；只含 App target 本身
    static var productionRoot: URL {
        iosRoot.appending(path: "BuyLedger")
    }
}

// MARK: - Internal Method

extension DesignSystemSourceScanner {

    /// 掃描幣別名稱查表呼叫
    ///
    /// - Parameter root: 掃描根目錄，預設為產品程式碼
    /// - Returns: 唯一入口以外命中 `localizedString(forCurrencyCode:)` 的位置
    /// - Throws: 原始檔讀取失敗時丟出錯誤
    static func currencyLookupViolations(
        under root: URL = DesignSystemSourceScanner.productionRoot
    ) throws -> [Violation] {
        try findViolations(
            under: root,
            matching: DesignSystemSourcePatterns.currencyLookupPattern,
            excludingRelativePaths: ["Shared/Localization/CurrencyDisplayName.swift"]
        )
    }

    /// 掃描由 `locale` 自行推導語言的寫法
    ///
    /// - Parameter root: 掃描根目錄，預設為產品程式碼
    /// - Returns: 唯一入口以外命中 `languageCode?.identifier` 的位置
    /// - Throws: 原始檔讀取失敗時丟出錯誤
    static func languageDerivationViolations(
        under root: URL = DesignSystemSourceScanner.productionRoot
    ) throws -> [Violation] {
        try findViolations(
            under: root,
            matching: DesignSystemSourcePatterns.languageDerivationPattern,
            excludingRelativePaths: ["Shared/Localization/AppLanguage.swift"]
        )
    }

    /// 以規則十一分類原始碼，供詞法案例測試使用，不接受行級豁免
    ///
    /// - Parameter source: 待分類的完整原始碼片段
    /// - Returns: 尺寸分類引用的違規行號，從第一行的 1 起算
    /// - Note: 規則十一不掃正式原始碼，只有詞法案例測試 `sizeClassViolations_規格範例表各列_分類結果符合預期` 使用
    /// - Note: 詞法保證只涵蓋 `DesignSystemSourceLexer` 建模的形式：`//` 行註解、非巢狀的 `/* … */` 區塊註解、單行與多行一般字串
    /// - Note: 字串內插、原始字串與擴充分隔符號 (`#"…"#`)、正規表示式字面值、巢狀區塊註解不在保證範圍內，遇到這些形式時人工複核
    static func sizeClassViolations(in source: String) -> [Int] {
        violatingLineNumbers(
            in: source,
            matching: DesignSystemSourcePatterns.sizeClassReferencePattern,
            shouldHonorExemptions: shouldHonorSizeClassExemptions
        )
    }

    /// 掃描根目錄中的違規位置，忽略註解與字串內容
    ///
    /// - Parameters:
    ///   - root: 要掃描的目錄
    ///   - pattern: 要比對的違規樣式
    ///   - excludedFileNames: 不掃描的檔名集合
    ///   - excludedRelativePaths: 不掃描的相對路徑集合
    ///   - shouldHonorExemptions: 是否略過帶有豁免標記的違規行
    /// - Returns: 按檔名與行號排序的設計系統違規清單
    /// - Throws: 原始檔讀取失敗或無法列出目錄內容時丟出錯誤
    static func findViolations(
        under root: URL,
        matching pattern: NSRegularExpression,
        excludingFilesNamed excludedFileNames: Set<String> = [],
        excludingRelativePaths excludedRelativePaths: Set<String> = [],
        shouldHonorExemptions: Bool = true
    ) throws -> [Violation] {
        var violations: [Violation] = []

        for file in try SwiftSourceFiles.swiftFiles(under: root) {
            let relativeFile = SwiftSourceFiles.relativePath(of: file, under: root)
            guard !excludedFileNames.contains(file.lastPathComponent),
                  !excludedRelativePaths.contains(relativeFile) else {
                continue
            }

            let source = try String(contentsOf: file, encoding: .utf8)
            let lineNumbers = violatingLineNumbers(
                in: source,
                matching: pattern,
                shouldHonorExemptions: shouldHonorExemptions
            )
            for lineNumber in lineNumbers {
                violations.append(Violation(file: relativeFile, line: lineNumber))
            }
        }

        return violations.sorted { left, right in
            (left.file, left.line) < (right.file, right.line)
        }
    }

    /// 逐行剝除註解與字串，再以指定樣式分類記憶體內的原始碼
    ///
    /// - Parameters:
    ///   - source: 待分類的完整原始碼片段
    ///   - pattern: 要比對的違規樣式
    ///   - shouldHonorExemptions: 是否略過帶有豁免標記的違規行
    /// - Returns: 違規行號，從第一行的 1 起算
    static func violatingLineNumbers(
        in source: String,
        matching pattern: NSRegularExpression,
        shouldHonorExemptions: Bool
    ) -> [Int] {
        var lineNumbers: [Int] = []
        var stripMode = DesignSystemSourceLexer.StripMode.normal
        for (index, rawLine) in source.components(separatedBy: "\n").enumerated() {
            let stripped = DesignSystemSourceLexer.stripCommentsAndStrings(
                from: rawLine,
                mode: &stripMode
            )
            guard lineViolates(pattern, in: stripped) else {
                continue
            }
            if shouldHonorExemptions && exemptionReason(onRawLine: rawLine) != nil {
                continue
            }
            lineNumbers.append(index + 1)
        }
        return lineNumbers
    }

    /// 掃描根目錄下所有具名豁免標記
    ///
    /// - Parameter root: 掃描根目錄
    /// - Returns: 豁免標記清單
    /// - Throws: 原始檔讀取失敗時丟出錯誤
    static func findExemptionMarkers(under root: URL) throws -> [ExemptionMarker] {
        var markers: [ExemptionMarker] = []

        for file in try SwiftSourceFiles.swiftFiles(under: root) {
            let rawLines = try String(contentsOf: file, encoding: .utf8)
                .components(separatedBy: "\n")

            for (index, rawLine) in rawLines.enumerated() {
                guard let reason = exemptionReason(onRawLine: rawLine) else {
                    continue
                }
                markers.append(
                    ExemptionMarker(
                        violation: Violation(
                            file: SwiftSourceFiles.relativePath(of: file, under: root),
                            line: index + 1
                        ),
                        reason: reason
                    )
                )
            }
        }

        return markers.sorted { left, right in
            (left.violation.file, left.violation.line)
                < (right.violation.file, right.violation.line)
        }
    }

    /// 幣別名稱查表違規的失敗訊息
    ///
    /// - Parameter violations: 查表的違規位置
    /// - Returns: 指出替代寫法與違規位置的訊息
    static func currencyLookupFailureMessage(_ violations: [Violation]) -> String {
        "production code 不得建立第二份幣別名稱查表，改用 "
            + "`CurrencyDisplayName.localizedName(code:locale:)`：\(describe(violations))"
    }

    /// 自行推導語言違規的失敗訊息
    ///
    /// - Parameter violations: 推導語言的違規位置
    /// - Returns: 指出替代寫法與違規位置的訊息
    static func languageDerivationFailureMessage(_ violations: [Violation]) -> String {
        "production code 不得自行以 locale 推導語言，改用 `AppLanguage(locale:)`："
            + describe(violations)
    }

    /// 把豁免清單轉成文字，第一行是筆數，之後逐筆列出檔案、行號與理由
    ///
    /// - Parameter markers: 要列出的豁免標記
    /// - Returns: 沒有寫理由的標記以「(無理由)」列出
    static func describeExemptions(_ markers: [ExemptionMarker]) -> String {
        let entries = markers.map { marker in
            let reason = marker.reason.isEmpty ? "(無理由)" : marker.reason
            return "\(marker.violation.file):\(marker.violation.line)，理由：\(reason)"
        }
        return (["目前有效豁免 \(markers.count) 筆"] + entries).joined(separator: "\n")
    }

    /// 把違規清單格式化為人可讀的條列訊息
    ///
    /// - Parameter violations: 要呈現在失敗訊息中的違規清單
    /// - Returns: 包含檔案相對路徑與行號的違規說明
    static func describe(_ violations: [Violation]) -> String {
        violations.map { "\($0.file):\($0.line)" }.joined(separator: "、")
    }
}

// MARK: - Private Method

private extension DesignSystemSourceScanner {

    /// 規則十一是否略過行級豁免，固定不略過
    static var shouldHonorSizeClassExemptions: Bool {
        false
    }

    /// 具名豁免標記的前綴；理由文字為冒號後的內容
    static var exemptionMarkerPrefix: String {
        "design-system-scan-exempt:"
    }

    /// 測試 target 所在的 iOS 平台目錄
    static var iosRoot: URL {
        TestPaths.iosRoot
    }

    /// 判定已剝除註解與字串的一行程式碼是否命中違規樣式
    ///
    /// - Parameters:
    ///   - pattern: 要比對的違規樣式
    ///   - text: 已剝除註解與字串的一行程式碼
    /// - Returns: 該行是否違反規則
    static func lineViolates(_ pattern: NSRegularExpression, in text: String) -> Bool {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        var hasViolation = false

        pattern.enumerateMatches(in: text, range: range) { result, _, stop in
            guard let result, let matchRange = Range(result.range, in: text) else {
                return
            }

            if pattern === DesignSystemSourcePatterns.namedHueTokenPattern,
               result.range(at: 1).location != NSNotFound {
                guard isBareHueTokenInValuePosition(
                    in: text,
                    matchStart: matchRange.lowerBound
                ) else {
                    return
                }
            }

            hasViolation = true
            stop.pointee = true
        }

        return hasViolation
    }

    /// 判斷裸前置點色相字面值是否落在顏色值位置
    ///
    /// - Parameters:
    ///   - text: 已剝除註解與字串的一行程式碼
    ///   - matchStart: 裸色相名稱在該行中的起始位置
    /// - Returns: 是否為顏色值位置中的裸色相名稱
    static func isBareHueTokenInValuePosition(in text: String, matchStart: String.Index) -> Bool {
        var depth = 0
        var index = matchStart

        while index > text.startIndex {
            index = text.index(before: index)
            let character = text[index]

            if character == ")" || character == "]" {
                depth += 1
                continue
            }
            guard character == "(" || character == "[" else {
                continue
            }
            if depth != 0 {
                depth -= 1
                continue
            }

            if character == "[" {
                return true
            }

            var identifierStart = index
            while identifierStart > text.startIndex {
                let previous = text.index(before: identifierStart)
                guard text[previous].isLetter
                    || text[previous].isNumber
                    || text[previous] == "_" else {
                    break
                }
                identifierStart = previous
            }
            guard identifierStart < index else {
                return true
            }

            let isPrecededByDot = identifierStart > text.startIndex
                && text[text.index(before: identifierStart)] == "."
            let isTypeInitializerCall = !isPrecededByDot && text[identifierStart].isUppercase
            return !isTypeInitializerCall
        }

        return false
    }

    /// 取得該行具名豁免標記的理由，去除頭尾空白
    ///
    /// - Parameter rawLine: 尚未剝除註解與字串的一行原始碼
    /// - Returns: 豁免理由；沒有標記時為 `nil`，未附理由時為空字串
    static func exemptionReason(onRawLine rawLine: String) -> String? {
        guard let range = rawLine.range(of: exemptionMarkerPrefix) else {
            return nil
        }
        return rawLine[range.upperBound...].trimmingCharacters(in: .whitespaces)
    }
}
