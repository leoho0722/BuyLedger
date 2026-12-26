//
//  DisplayFormatLocaleScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

/// 顯示格式必須明確帶 locale 的守門測試，掃描正式原始碼中系統樣式的鏈是否帶 `.locale(locale)`
struct DisplayFormatLocaleScanTests {

    /// 驗證掃描能找到正式原始碼中的檔案與錨點，找不到時表示掃描路徑或樣式已失效
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func scanSources_正式原始碼_找到檔案與錨點() throws {
        // Given
        let root = productionRoot

        // When
        let result = try scanSources(under: root)

        // Then
        #expect(result.fileCount > 0, "掃到 0 個 Swift 檔，掃描路徑疑似失效：\(root.path)")
        #expect(!result.hits.isEmpty, "掃到 0 處顯示格式錨點，掃描樣式疑似失效")
    }

    /// 驗證正式原始碼的每處系統顯示格式都明確帶 locale，漏帶的位置會列出
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func scanSources_正式原始碼_顯示格式皆帶locale() throws {
        // Given
        let root = productionRoot

        // When
        let result = try scanSources(under: root)

        // Then
        let violations = result.hits.filter { $0.verdict == .violation }
        #expect(
            violations.isEmpty,
            """
            以下系統顯示格式沒有在同一個運算式內帶 `.locale(locale)` 或 `locale:`，
            會跟著裝置語系而不是 App 語言：\(describe(violations))
            """
        )
    }

    /// 驗證合成樣本依規則判定：帶 locale 的通過，漏帶的列出行號，註解、字串、輸入欄與圖表例外不列入
    ///
    /// - Parameter scenario: 合成的原始碼、檔名與預期違規的行號
    @Test(arguments: SyntheticCase.cases)
    func scanSource_合成樣本_依規則判定違規行(scenario: SyntheticCase) {
        // Given
        let source = scenario.source

        // When
        let hits = scanSource(source, file: scenario.file)

        // Then
        let violationLines = Set(hits.filter { $0.verdict == .violation }.map(\.line))
        #expect(violationLines.sorted() == scenario.expectedViolationLines, "\(scenario.name)")
    }
}

// MARK: - Nested Types

extension DisplayFormatLocaleScanTests {

    /// 掃描的錨點：必須在同一個運算式內帶 locale 的系統顯示樣式，與一律使用裝置語系的呼叫
    enum Anchor: CaseIterable {

        /// 幣別樣式 `.currency(`
        case currency

        /// 百分比樣式 `.percent`
        case percent

        /// 日期時間樣式 `.dateTime`
        case dateTime

        /// 數字樣式加精度 `.number.precision(`
        case numberPrecision

        /// 日期樣式型別 `Date.FormatStyle`，後面接 `(` 或小寫成員
        case dateFormatStyle

        /// 空引數的 `.formatted()`，使用裝置語系
        case emptyFormatted

        /// 帶 `date:` 的 `.formatted(date:`，使用裝置語系
        case formattedWithDate

        /// 比對此錨點的正規表示式，名稱後不接英數字以免誤中 `.percentUpToOneFractionDigit` 這類自訂樣式
        ///
        /// - Note: 不用 `\b`：Swift Regex 預設依 Unicode 斷詞，`.dateTime.month()` 的 `.` 不算詞界
        var regex: Regex<Substring> {
            switch self {
            case .currency:
                return /\.currency\(/

            case .percent:
                return /\.percent(?![A-Za-z0-9_])/

            case .dateTime:
                return /\.dateTime(?![A-Za-z0-9_])/

            case .numberPrecision:
                return /\.number\s*\.precision\(/

            case .dateFormatStyle:
                return /Date\.FormatStyle(?=\(|\.[a-z])/

            case .emptyFormatted:
                return /\.formatted\(\)/

            case .formattedWithDate:
                return /\.formatted\(date:/
            }
        }
    }

    /// 一處錨點的判定結果
    enum Verdict {

        /// 運算式內有 `.locale(` 或 `locale:`
        case passed

        /// 數值輸入欄：錨點前緊接 `format:`，而且運算式含 `.grouping(.never)`
        case exemptedInput

        /// 三個圖表元件檔的無障礙座標軸 `$0.formatted()`
        case exemptedChart

        /// 沒有帶 locale，也不屬於例外
        case violation
    }

    /// 掃描命中的一處錨點
    struct Hit {

        /// 相對於掃描根目錄的檔案路徑
        let file: String

        /// 錨點所在的行號，從 1 開始
        let line: Int

        /// 命中的錨點種類
        let anchor: Anchor

        /// 判定結果
        let verdict: Verdict
    }

    /// 掃描根目錄的結果
    struct ScanResult {

        /// 掃描的 Swift 檔案數
        let fileCount: Int

        /// 全部錨點的命中與判定
        let hits: [Hit]
    }

    /// 合成樣本：一段原始碼與預期違規的行號
    struct SyntheticCase: Sendable {

        /// 各種寫法的合成樣本，涵蓋規則的通過、違規、註解、字串、輸入欄與圖表例外
        static let cases = [
            SyntheticCase(
                name: "型別標註的鏈帶 locale",
                source: "let style: Date.FormatStyle = .dateTime.month().locale(locale)",
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "型別標註的鏈漏帶 locale",
                source: "let style: Date.FormatStyle = .dateTime.month()",
                expectedViolationLines: [1]
            ),
            SyntheticCase(
                name: "多行鏈帶 locale",
                source: """
                let text = date.formatted(
                    .dateTime
                        .month(.abbreviated)
                        .day()
                        .locale(locale)
                )
                """,
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "多行鏈漏帶 locale",
                source: """
                let text = date.formatted(
                    .dateTime
                        .month(.abbreviated)
                        .day()
                )
                """,
                expectedViolationLines: [2]
            ),
            SyntheticCase(
                name: "跨行的 .number 鏈帶 locale",
                source: """
                let text = value.formatted(
                    .number
                        .precision(.fractionLength(0...1))
                        .locale(locale)
                )
                """,
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "跨行的 .number 鏈漏帶 locale",
                source: """
                let text = value.formatted(
                    .number
                        .precision(.fractionLength(0...1))
                )
                """,
                expectedViolationLines: [2]
            ),
            SyntheticCase(
                name: "引數換行的 Date.FormatStyle( 帶 locale",
                source: """
                let style = Date.FormatStyle(
                    date: .abbreviated,
                    time: .omitted,
                    locale: locale
                )
                """,
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "引數換行的 Date.FormatStyle( 漏帶 locale",
                source: """
                let style = Date.FormatStyle(
                    date: .abbreviated,
                    time: .omitted
                )
                """,
                expectedViolationLines: [1]
            ),
            SyntheticCase(
                name: "format: Date.FormatStyle( 漏帶 locale",
                source: "Text(date, format: Date.FormatStyle(date: .abbreviated, time: .omitted))",
                expectedViolationLines: [1]
            ),
            SyntheticCase(
                name: "閉包內指派的樣式漏帶 locale",
                source: """
                let titles = dates.map { date in
                    var style = Date.FormatStyle.dateTime.month()
                    style.calendar = calendar
                    return date.formatted(style)
                }
                """,
                expectedViolationLines: [2]
            ),
            SyntheticCase(
                name: "閉包內指派的樣式帶 locale",
                source: """
                let titles = dates.map { date in
                    var style = Date.FormatStyle.dateTime.month().locale(locale)
                    style.calendar = calendar
                    return date.formatted(style)
                }
                """,
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "另一行才指派 locale 不算帶 locale",
                source: """
                var style = Date.FormatStyle.dateTime.month()
                style.locale = locale
                """,
                expectedViolationLines: [1]
            ),
            SyntheticCase(
                name: "行註解與區塊註解內的樣式不掃描",
                source: """
                // let style = Date.FormatStyle.dateTime.month()
                /* date.formatted(.dateTime.year()) */
                let value = 1
                """,
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "字串字面值內的樣式不掃描",
                source: #"let sample = "date.formatted(.dateTime.month())""#,
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "字串插值內的樣式漏帶 locale",
                source: #"let text = "Total \(amount.formatted(.currency(code: "TWD")))""#,
                expectedViolationLines: [1]
            ),
            SyntheticCase(
                name: "字串插值內的樣式帶 locale",
                source: #"""
                let text = "Total \(amount.formatted(.currency(code: "TWD").locale(locale)))"
                """#,
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "數值輸入欄停用千分位分隔符屬於例外",
                source: """
                TextField(
                    "Amount",
                    value: $amount,
                    format: .number.precision(.fractionLength(0)).grouping(.never)
                )
                """,
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "數值輸入欄沒有停用千分位分隔符也沒有 locale",
                source: """
                TextField(
                    "Amount",
                    value: $amount,
                    format: .number.precision(.fractionLength(0))
                )
                """,
                expectedViolationLines: [4]
            ),
            SyntheticCase(
                name: "BLBarChart 的空引數 formatted 屬於例外",
                source: "let labels = values.map { $0.formatted() }",
                file: "BLBarChart.swift",
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "BLDonutChart 的空引數 formatted 屬於例外",
                source: "let labels = values.map { $0.formatted() }",
                file: "BLDonutChart.swift",
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "BLSparkline 的空引數 formatted 屬於例外",
                source: "let labels = values.map { $0.formatted() }",
                file: "BLSparkline.swift",
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "其他檔的空引數 formatted 違規",
                source: "let labels = values.map { $0.formatted() }",
                file: "OtherView.swift",
                expectedViolationLines: [1]
            ),
            SyntheticCase(
                name: "帶 date: 的 formatted 使用裝置語系而違規",
                source: "let text = date.formatted(date: .abbreviated, time: .omitted)",
                expectedViolationLines: [1]
            ),
            SyntheticCase(
                name: "自訂樣式與名稱相近的成員不是錨點",
                source: """
                let a = amount.formatted(.twd(locale: locale))
                let b = ratio.formatted(.percentUpToOneFractionDigit(locale: locale))
                let c = code.formatted(.currencyName(locale: locale))
                let d = date.formatted(
                    .verbatim(format, locale: locale, timeZone: timeZone, calendar: calendar)
                )
                """,
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "locale 在別的引數不算帶 locale",
                source: "makeLabel(value.formatted(.percent), locale: locale)",
                expectedViolationLines: [1]
            ),
            SyntheticCase(
                name: "深度 0 的逗號結束運算式，逗號之後的 locale 不算帶 locale",
                source: "makeRow(format: .percent, locale: locale)",
                expectedViolationLines: [1]
            ),
            SyntheticCase(
                name: "多處錨點各自列出違規行號",
                source: #"""
                let first = a.formatted(.dateTime.year())
                let second = b.formatted(.dateTime.year().locale(locale))
                let third = c.formatted(.currency(code: "TWD"))
                """#,
                expectedViolationLines: [1, 3]
            ),
            SyntheticCase(
                name: "百分比鏈帶 locale",
                source: """
                let p = ratio.formatted(.percent.precision(.fractionLength(1)).locale(locale))
                """,
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "名稱是 percent 的屬性不是錨點",
                source: "let text = Text(goal.percent, format: .percent)",
                expectedViolationLines: [1]
            ),
            SyntheticCase(
                name: "只讀取名稱是 percent 的屬性",
                source: "let percent = Int(goal.percent)",
                expectedViolationLines: []
            ),
            SyntheticCase(
                name: "型別位置的 Date.FormatStyle 不是錨點",
                source: "var weekdays: [Date.FormatStyle.Symbol.Weekday] = []",
                expectedViolationLines: []
            ),
        ]

        /// 樣本的情境說明，失敗時用來辨認
        let name: String

        /// 合成的原始碼
        let source: String

        /// 樣本所屬的檔名；圖表例外依檔名判定
        var file = "Sample.swift"

        /// 預期違規的行號，由小到大
        let expectedViolationLines: [Int]
    }
}

// MARK: - Private Method

private extension DisplayFormatLocaleScanTests {

    /// 受掃描的正式程式碼目錄，只含 App target 本身
    var productionRoot: URL {
        TestPaths.iosRoot.appending(path: "BuyLedger")
    }

    /// 掃描根目錄下全部 Swift 檔的顯示格式錨點
    ///
    /// - Parameter root: 掃描根目錄
    /// - Returns: 掃描的檔案數與全部錨點的判定
    /// - Throws: 原始檔列舉或讀取失敗時丟出錯誤
    func scanSources(under root: URL) throws -> ScanResult {
        let files = try SwiftSourceFiles.swiftFiles(under: root)
        var hits: [Hit] = []
        for file in files {
            let content = try String(contentsOf: file, encoding: .utf8)
            let relativePath = SwiftSourceFiles.relativePath(of: file, under: root)
            hits += scanSource(content, file: relativePath)
        }
        return ScanResult(fileCount: files.count, hits: hits)
    }

    /// 掃描一段原始碼的顯示格式錨點
    ///
    /// - Parameters:
    ///   - content: 原始碼內容
    ///   - file: 顯示在訊息中的檔案路徑，圖表例外依它的檔名判定
    /// - Returns: 這段原始碼內全部錨點的判定
    func scanSource(_ content: String, file: String) -> [Hit] {
        let source = strippedSource(of: content)
        var hits: [Hit] = []
        for anchor in Anchor.allCases {
            for match in source.matches(of: anchor.regex) {
                let start = match.range.lowerBound
                guard anchor != .percent || !isMember(ofValueBefore: source[..<start]) else {
                    continue
                }
                let result = verdict(
                    anchor: anchor,
                    expression: expression(in: source, from: start),
                    precedingText: source[..<start].suffix(80),
                    file: file
                )
                let line = source[..<start].filter { $0 == "\n" }.count + 1
                hits.append(
                    Hit(
                        file: file,
                        line: line,
                        anchor: anchor,
                        verdict: result
                    )
                )
            }
        }
        return hits
    }

    /// 檢查錨點是不是某個值的成員，例如 `goal.percent`；這時它是同名的屬性，不是系統顯示樣式
    ///
    /// - Parameter text: 錨點之前的原始碼
    /// - Returns: 緊接在小寫開頭的名稱、`)` 或 `]` 之後時為 `true`
    func isMember(ofValueBefore text: Substring) -> Bool {
        guard let last = text.last else {
            return false
        }
        guard last != ")", last != "]" else {
            return true
        }
        let name = text.reversed().prefix { $0.isLetter || $0.isNumber || $0 == "_" }
        return name.last?.isLowercase == true
    }

    /// 移除註解與字串內容，保留行數；字串插值內的程式碼會保留
    ///
    /// - Parameter content: 原始碼內容
    /// - Returns: 逐行剝除並以換行接回的原始碼
    func strippedSource(of content: String) -> String {
        var mode = SwiftSourceStripping.StripMode.normal
        return content
            .components(separatedBy: "\n")
            .map { SwiftSourceStripping.stripCommentsAndStrings(from: $0, mode: &mode) }
            .joined(separator: "\n")
    }

    /// 取出從錨點起算的運算式範圍
    ///
    /// - Parameters:
    ///   - source: 剝除註解與字串後的原始碼
    ///   - start: 錨點的第一個字元
    /// - Returns: 範圍到深度 0 的逗號、未配對的右括號，或深度 0 且下一個非空白行不以 `.` 開頭的換行為止
    func expression(in source: String, from start: String.Index) -> Substring {
        var depth = 0
        var index = start
        while index < source.endIndex {
            switch source[index] {
            case "(", "[", "{":
                depth += 1

            case ")", "]", "}":
                guard depth > 0 else {
                    return source[start..<index]
                }
                depth -= 1

            case ",":
                if depth == 0 {
                    return source[start..<index]
                }

            case "\n":
                if depth == 0, !isContinuedByDot(after: index, in: source) {
                    return source[start..<index]
                }

            default:
                break
            }
            index = source.index(after: index)
        }
        return source[start...]
    }

    /// 判斷換行後的下一個非空白字元是否為 `.`，也就是鏈式呼叫是否接續到下一行
    ///
    /// - Parameters:
    ///   - newline: 換行字元的位置
    ///   - source: 剝除註解與字串後的原始碼
    /// - Returns: 下一個非空白字元是 `.` 時為 `true`
    func isContinuedByDot(after newline: String.Index, in source: String) -> Bool {
        let remaining = source[source.index(after: newline)...]
        return remaining.first { !$0.isWhitespace } == "."
    }

    /// 依規則判定一處錨點
    ///
    /// - Parameters:
    ///   - anchor: 命中的錨點種類
    ///   - expression: 從錨點起算的運算式範圍
    ///   - precedingText: 錨點前方的一小段文字，用來辨認輸入欄的 `format:`
    ///   - file: 錨點所在檔案的路徑
    /// - Returns: 通過、例外或違規
    func verdict(
        anchor: Anchor,
        expression: Substring,
        precedingText: Substring,
        file: String
    ) -> Verdict {
        if expression.contains(/\.locale\(|(?:^|[^A-Za-z0-9_])locale:/) {
            return .passed
        }
        let isFormatArgument = precedingText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .hasSuffix("format:")
        if isFormatArgument, expression.contains(".grouping(.never)") {
            return .exemptedInput
        }
        // 無障礙座標軸以空引數 `$0.formatted()` 格式化的三個圖表元件檔名，依規定列為例外
        let chartFileNames: Set<String> = [
            "BLBarChart.swift",
            "BLDonutChart.swift",
            "BLSparkline.swift",
        ]
        let fileName = URL(fileURLWithPath: file).lastPathComponent
        if anchor == .emptyFormatted, chartFileNames.contains(fileName) {
            return .exemptedChart
        }
        return .violation
    }

    /// 把違規清單格式化為人可讀的條列訊息，同一行有多處錨點時只列一次
    ///
    /// - Parameter violations: 違規的錨點
    /// - Returns: 每行一處「相對路徑:行號」的訊息，換行開頭
    func describe(_ violations: [Hit]) -> String {
        violations
            .sorted { lhs, rhs in (lhs.file, lhs.line) < (rhs.file, rhs.line) }
            .map { "\($0.file):\($0.line)" }
            .reduce(into: [String]()) { locations, location in
                if locations.last != location {
                    locations.append(location)
                }
            }
            .map { "\n- \($0)" }
            .joined()
    }
}
