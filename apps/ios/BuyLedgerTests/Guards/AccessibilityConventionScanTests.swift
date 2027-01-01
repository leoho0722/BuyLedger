//
//  AccessibilityConventionScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/31.
//

import Foundation
import Testing

/// 無障礙慣例的單元測試，以掃描正式原始碼守門選取特徵、減少動態效果與圖表描述三條規則
struct AccessibilityConventionScanTests {

    /// 驗證正式原始碼中以條件式勾號表示選取的列都加上 `isSelected` 標準特徵，讓 VoiceOver 與 rotor 能辨識選取狀態
    ///
    /// - Throws: 讀取原始檔或建立比對規則失敗時丟出錯誤
    @Test
    func findSelectionTraitViolations_正式原始碼_選取勾號使用標準特徵() throws {
        // Given
        let root = productionRoot

        // When
        let violations = try findSelectionTraitViolations(under: root)

        // Then
        #expect(
            violations.isEmpty,
            "以下位置渲染條件式選取勾號卻未加 .isSelected 標準特徵：\(describe(violations))"
        )
    }

    /// 驗證正式原始碼中每個 `animation` 修飾子與 `withAnimation` 都在呼叫行與其後兩行內，或動畫值的宣告本體內判斷 `reduceMotion`
    ///
    /// - Throws: 讀取原始檔失敗時丟出錯誤
    @Test
    func findUnguardedAnimationDeclarations_正式原始碼_動畫遵循減少動態效果偏好() throws {
        // Given
        let root = productionRoot

        // When
        let violations = try findUnguardedAnimationDeclarations(under: root)

        // Then
        #expect(violations.isEmpty, "以下位置宣告動畫卻未判斷減少動態效果偏好：\(describe(violations))")
    }

    // spectra-scenario: motion-preference-adaptation / An unguarded animation fails the scan
    /// 驗證直接寫出或經同檔宣告引用的動畫沒有判斷偏好時回報檔案與行號，有判斷的寫法與註解不回報
    ///
    /// - Throws: 暫存目錄建立、寫入或讀取失敗時丟出錯誤
    @Test
    func findUnguardedAnimationDeclarations_合成未判斷偏好的原始碼_回報該位置() throws {
        // Given
        let root = try makeSourceTree([
            "DirectModifier.swift": """
                @Environment(\\.accessibilityReduceMotion) private var reduceMotion

                var body: some View {
                    content
                        .animation(.easeInOut, value: isExpanded)
                }
                """,
            "DirectTransaction.swift": """
                func expand() {
                    withAnimation(.spring) {
                        isExpanded = true
                    }
                }
                """,
            "UnguardedSymbol.swift": """
                var body: some View {
                    content
                        .animation(pressAnimation, value: isPressed)
                }

                var pressAnimation: Animation? {
                    .easeOut
                }
                """,
            "GuardedCallSite.swift": """
                func expand() {
                    withAnimation(reduceMotion ? nil : .spring) {
                        isExpanded = true
                    }
                }
                """,
            "GuardedSymbol.swift": """
                var body: some View {
                    content
                        .animation(pressAnimation, value: isPressed)
                }

                var pressAnimation: Animation? {
                    if isEnabled {
                        return reduceMotion ? nil : .easeOut
                    }
                    return nil
                }
                """,
            "Commented.swift": """
                // 展開時不使用 withAnimation
                /// 不要寫 .animation(.easeInOut, value: isExpanded)
                """,
        ])
        defer {
            try? FileManager.default.removeItem(at: root) // 失敗可忽略，目錄名稱含 UUID，不影響其他測試
        }

        // When
        let violations = try findUnguardedAnimationDeclarations(under: root)

        // Then
        #expect(
            violations.map { "\($0.file):\($0.line)" } == [
                "DirectModifier.swift:5",
                "DirectTransaction.swift:2",
                "UnguardedSymbol.swift:3",
            ]
        )
    }

    // spectra-scenario: chart-accessibility / Every chart component is covered
    /// 驗證正式原始碼的每個圖表元件都提供原生圖表描述，而且掃描找得到三個圖表元件
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func findChartSources_正式原始碼的圖表元件_都提供原生圖表描述() throws {
        // Given
        let sources = try GuardSourceSnapshots.strippedApp.get().strippedSources

        // When
        let charts = findChartSources(in: sources)

        // Then
        #expect(
            Set(charts.map(\.file)).isSuperset(of: [
                "Shared/DesignSystem/Components/Charts/BLBarChart.swift",
                "Shared/DesignSystem/Components/Charts/BLDonutChart.swift",
                "Shared/DesignSystem/Components/Charts/BLSparkline.swift",
            ])
        )
        #expect(charts.filter(\.isMissingDescriptor).map(\.file) == [])
    }

    /// 驗證以名稱、所在目錄或 Swift Charts 認出的圖表缺少描述時會列出，有描述與只使用圖表元件的檔案不列出
    @Test
    func findChartSources_合成缺少描述的圖表_逐一列出() {
        // Given
        let sources = [
            "Features/SalesChart.swift": """
                struct SalesChart: View {
                    var body: some View { Path() }
                }
                """,
            "Features/TrendCard.swift": """
                struct TrendCard: View {
                    var body: some View { Chart(points) { LineMark($0) } }
                }
                """,
            "Shared/DesignSystem/Components/Charts/BLGauge.swift": """
                struct BLGauge<Label: View>: View {
                    var body: some View { Circle() }
                }
                """,
            "Features/TwoCharts.swift": """
                struct TwoCharts: View {
                    var body: some View {
                        Chart { BarMark(first) }
                            .accessibilityChartDescriptor(descriptor)
                        Chart { BarMark(second) }
                    }
                }
                """,
            "Features/DescribedChart.swift": """
                struct DescribedChart: View {
                    var body: some View {
                        Chart(points) { BarMark($0) }
                            .accessibilityChartDescriptor(descriptor)
                    }
                }
                """,
            "Features/CostCard.swift": """
                struct CostCard: View {
                    var body: some View { BLDonutChart(segments: segments) }
                }
                """,
        ]

        // When
        let missing = findChartSources(in: sources).filter(\.isMissingDescriptor).map(\.file)

        // Then
        #expect(
            missing == [
                "Features/SalesChart.swift",
                "Features/TrendCard.swift",
                "Features/TwoCharts.swift",
                "Shared/DesignSystem/Components/Charts/BLGauge.swift",
            ]
        )
    }

    /// 驗證正式原始碼目錄能掃到 Swift 檔案，避免目錄解析錯誤時因掃描結果為空而通過
    ///
    /// - Throws: 掃描檔案失敗時丟出錯誤
    @Test
    func swiftFiles_正式原始碼目錄_至少有一個可掃描檔案() throws {
        // Given
        let root = productionRoot

        // When
        let files = try SwiftSourceDirectory(root: root).swiftFiles()

        // Then
        #expect(
            !files.isEmpty,
            "掃描到 0 個 Swift 檔案，productionRoot 疑似解析錯誤：\(productionRoot.path)"
        )
    }
}

// MARK: - Nested Types

private extension AccessibilityConventionScanTests {

    /// 掃描命中的違規位置
    struct Violation {

        /// 相對於掃描根目錄的檔案路徑
        let file: String

        /// 命中所在的行號，從 1 開始
        let line: Int
    }

    /// 掃描出的建構單元
    struct ViewUnit {

        /// 該單元涵蓋的原始檔行內容
        let lines: [String]

        /// 該單元第一行對應原始檔的行號，從 1 開始
        let startLineNumber: Int
    }

    /// 畫出圖表的原始檔
    struct ChartSource {

        /// 相對於掃描根目錄的檔案路徑
        let file: String

        /// 檔案內需要描述的圖表數
        let chartCount: Int

        /// 檔案內掛上原生圖表描述的次數
        let descriptorCount: Int

        /// 圖表數是否多於描述次數
        var isMissingDescriptor: Bool {
            descriptorCount < chartCount
        }
    }
}

// MARK: - Private Method

private extension AccessibilityConventionScanTests {

    /// 測試 target 所在的 iOS 平台目錄
    var iosRoot: URL {
        TestPaths().iosRoot
    }

    /// App target 的掃描目錄
    var productionRoot: URL {
        iosRoot.appending(path: "BuyLedger")
    }

    /// 掃描 `root` 內使用 `plain` 按鈕樣式的 View 單元，回報以條件式勾號表示選取卻未加 `isSelected` 特徵的位置
    ///
    /// - Parameter root: 掃描根目錄
    /// - Returns: 選取特徵違規清單
    /// - Throws: 讀取原始檔或建立比對規則失敗時丟出錯誤
    func findSelectionTraitViolations(under root: URL) throws -> [Violation] {
        // View 建構單元起點的比對規則
        let viewUnitBoundaryPattern = #"^\s*(?:private\s+|internal\s+|fileprivate\s+|static\s+)*func\s+\w+\s*\(|^\s*(?:private\s+|internal\s+|fileprivate\s+|static\s+)*var\s+\w+\s*:\s*some\s+View\b"#
        let boundary = try NSRegularExpression(pattern: viewUnitBoundaryPattern)
        var violations: [Violation] = []
        let directory = SwiftSourceDirectory(root: root)

        for file in try directory.swiftFiles() {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")

            for unit in viewUnits(in: lines, boundary: boundary) {
                guard unit.lines.contains(where: { $0.contains(".buttonStyle(.plain)") }) else {
                    continue
                }

                let checkmarkOffsets = conditionalCheckmarkOffsets(in: unit.lines)
                guard !checkmarkOffsets.isEmpty else {
                    continue
                }

                let unitText = unit.lines.joined(separator: "\n")
                let hasSelectedTrait = unitText.range(
                    of: #"accessibilityAddTraits\([^)]*isSelected"#,
                    options: .regularExpression
                ) != nil

                guard !hasSelectedTrait else {
                    continue
                }

                for offset in checkmarkOffsets {
                    violations.append(
                        Violation(
                            file: directory.relativePath(of: file),
                            line: unit.startLineNumber + offset
                        )
                    )
                }
            }
        }

        return violations.sorted { lhs, rhs in (lhs.file, lhs.line) < (rhs.file, rhs.line) }
    }

    /// 依 `viewUnitBoundaryPattern` 把原始碼行切成 View 建構單元
    ///
    /// - Parameters:
    ///   - lines: 原始碼各行
    ///   - boundary: 建構單元的宣告比對規則
    /// - Returns: View 建構單元清單
    func viewUnits(in lines: [String], boundary: NSRegularExpression) -> [ViewUnit] {
        var markers: [Int] = []
        for (index, line) in lines.enumerated() {
            let range = NSRange(line.startIndex..<line.endIndex, in: line)
            if boundary.firstMatch(in: line, range: range) != nil {
                markers.append(index)
            }
        }
        guard !markers.isEmpty else {
            return []
        }

        return markers.enumerated().map { position, start in
            let end = position + 1 < markers.count ? markers[position + 1] : lines.count
            return ViewUnit(lines: Array(lines[start..<end]), startLineNumber: start + 1)
        }
    }

    /// 找出條件式勾號圖示所在的行索引
    ///
    /// - Parameter lines: 原始碼各行
    /// - Returns: 條件式勾號出現位置
    func conditionalCheckmarkOffsets(in lines: [String]) -> [Int] {
        var offsets = Set<Int>()

        for (index, line) in lines.enumerated() where isInlineTernaryCheckmark(line) {
            offsets.insert(index)
        }

        for (index, line) in lines.enumerated() where isIfBlockOpening(line) {
            var depth = 1
            var cursor = index + 1
            while cursor < lines.count && depth > 0 {
                let bodyLine = lines[cursor]
                if isCheckmarkImageLine(bodyLine) {
                    offsets.insert(cursor)
                }
                depth += bodyLine.filter { $0 == "{" }.count
                depth -= bodyLine.filter { $0 == "}" }.count
                cursor += 1
            }
        }

        return offsets.sorted()
    }

    /// 判斷該行是否以三元運算式渲染勾號圖示
    ///
    /// - Parameter line: 待檢查的原始碼行
    /// - Returns: 該行是否為內嵌三元勾號
    func isInlineTernaryCheckmark(_ line: String) -> Bool {
        isCheckmarkImageLine(line) && line.contains("?") && line.contains(":")
    }

    /// 判斷該行是否為 checkmark SF Symbol 圖示
    ///
    /// - Parameter line: 待檢查的原始碼行
    /// - Returns: 該行是否為勾號圖片
    func isCheckmarkImageLine(_ line: String) -> Bool {
        !isCommentLine(line) && line.contains("Image(systemName:") && line.contains("\"checkmark")
    }

    /// 判斷該行是否為註解行 (以 `//` 開頭，涵蓋 `///` 文件註解與 `// MARK:`)
    ///
    /// - Parameter line: 待檢查的原始碼行
    /// - Returns: 該行是否為註解
    func isCommentLine(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces).hasPrefix("//")
    }

    /// 判斷該行是否為 `if` 陳述式的開啟行 (陳述式與 `{` 同一行)
    ///
    /// - Parameter line: 待檢查的原始碼行
    /// - Returns: 該行是否開啟 if 區塊
    func isIfBlockOpening(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.range(of: #"^if\b.*\{\s*$"#, options: .regularExpression) != nil
    }

    /// 把違規清單格式化為人可讀的條列訊息
    ///
    /// - Parameter violations: 掃描命中的違規位置
    /// - Returns: 人可讀的說明
    func describe(_ violations: [Violation]) -> String {
        violations.map { "\($0.file):\($0.line)" }.joined(separator: "、")
    }

    /// 掃描 `root` 內未判斷減少動態效果的 `animation` 修飾子與 `withAnimation`，回報違規位置
    ///
    /// - Parameter root: 掃描根目錄
    /// - Returns: 未判斷減少動態效果的動畫違規位置清單
    /// - Throws: 讀取原始檔失敗時丟出錯誤
    func findUnguardedAnimationDeclarations(under root: URL) throws -> [Violation] {
        var violations: [Violation] = []
        let directory = SwiftSourceDirectory(root: root)

        for file in try directory.swiftFiles() {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")

            for (index, line) in lines.enumerated()
                where declaresAnimation(line) && !isCommentLine(line) {
                let windowEnd = min(lines.count, index + 3)
                let window = lines[index..<windowEnd].joined(separator: "\n")
                if window.contains("reduceMotion") {
                    continue
                }

                if let symbol = animationValueSymbol(in: line),
                   declarationConsultsReduceMotion(symbol, in: lines) {
                    continue
                }

                violations.append(
                    Violation(
                        file: directory.relativePath(of: file),
                        line: index + 1
                    )
                )
            }
        }

        return violations.sorted { lhs, rhs in (lhs.file, lhs.line) < (rhs.file, rhs.line) }
    }

    /// 判斷該行是否使用 `animation` 修飾子或 `withAnimation`
    ///
    /// - Parameter line: 待檢查的原始碼行
    /// - Returns: 該行是否宣告動畫
    func declaresAnimation(_ line: String) -> Bool {
        line.contains(".animation(")
            || line.range(of: #"\bwithAnimation\b"#, options: .regularExpression) != nil
    }

    /// 取出 `animation` 修飾子第一個引數的識別字名稱
    ///
    /// - Parameter line: 含動畫宣告的原始碼行
    /// - Returns: 動畫值的識別名稱
    func animationValueSymbol(in line: String) -> String? {
        let pattern = #"\.animation\(\s*(?:Self\.|self\.)?([A-Za-z_][A-Za-z0-9_]*)\s*[,)]"#
        let expression: NSRegularExpression
        do {
            expression = try NSRegularExpression(pattern: pattern)
        } catch {
            return nil
        }

        let range = NSRange(line.startIndex..<line.endIndex, in: line)
        guard let match = expression.firstMatch(in: line, range: range),
              let symbolRange = Range(match.range(at: 1), in: line) else {
            return nil
        }

        return String(line[symbolRange])
    }

    /// 判斷同檔內某個屬性／函式的宣告本身是否判斷了減少動態效果偏好
    ///
    /// - Parameters:
    ///   - symbol: 動畫值的識別名稱
    ///   - lines: 原始碼各行
    /// - Returns: 宣告是否處理減少動態效果
    func declarationConsultsReduceMotion(_ symbol: String, in lines: [String]) -> Bool {
        let pattern = #"\b(?:var|func)\s+"#
            + NSRegularExpression.escapedPattern(for: symbol)
            + #"\b"#
        guard let declarationIndex = lines.firstIndex(where: {
            !isCommentLine($0) && $0.range(of: pattern, options: .regularExpression) != nil
        }) else {
            return false
        }

        var depth = 0
        var bodyLines: [String] = []
        let scanLimit = min(lines.count, declarationIndex + 60)

        for cursor in declarationIndex..<scanLimit {
            let line = lines[cursor]
            bodyLines.append(line)
            depth += line.filter { $0 == "{" }.count
            depth -= line.filter { $0 == "}" }.count
            if depth <= 0 {
                break
            }
        }

        return bodyLines.joined(separator: "\n").contains("reduceMotion")
    }

    /// 找出畫出圖表的原始檔：圖表元件目錄內或名稱以 `Chart`、`Sparkline` 結尾的 View，以及呼叫 Swift Charts 的檔案
    ///
    /// - Parameter sources: 以相對路徑為鍵、去掉註解與字串的原始碼
    /// - Returns: 依路徑排序的圖表原始檔
    func findChartSources(in sources: [String: String]) -> [ChartSource] {
        sources.keys.sorted().compactMap { file in
            let code = sources[file, default: ""]
            let isInChartDirectory = file.hasPrefix("Shared/DesignSystem/Components/Charts/")
            let viewCount = code
                .matches(of: /struct\s+([A-Za-z0-9_]+)\s*(?:<[^>{]*>)?\s*:\s*View(?![A-Za-z0-9_])/)
                .count { match in
                    isInChartDirectory
                        || match.output.1.hasSuffix("Chart")
                        || match.output.1.hasSuffix("Sparkline")
                }
            let chartCallCount = code.matches(of: /(?:^|[^A-Za-z0-9_.])Chart\s*[({]/).count
            let chartCount = max(viewCount, chartCallCount)
            guard chartCount > 0 else {
                return nil
            }

            return ChartSource(
                file: file,
                chartCount: chartCount,
                descriptorCount: code.matches(of: /\.accessibilityChartDescriptor\s*\(/).count
            )
        }
    }

    /// 建立只含指定原始檔的暫存目錄
    ///
    /// - Parameter sources: 以相對路徑為鍵的原始碼
    /// - Returns: 暫存目錄
    /// - Throws: 目錄建立或寫入失敗時丟出錯誤
    func makeSourceTree(_ sources: [String: String]) throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "AccessibilityScan-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for (path, source) in sources {
            try source.write(to: root.appending(path: path), atomically: true, encoding: .utf8)
        }
        return root
    }
}
