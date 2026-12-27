//
//  DesignSystemSourceScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/8/1.
//

import Foundation
import Testing

/// `DesignSystemSourceScanner` 的單元測試，以掃描產品程式碼守住色彩、幣別、語言與版面分類的單一入口
struct DesignSystemSourceScanTests {

    // MARK: - Properties

    /// 規則三的八種色相引用情境，預期行號逐列指定
    private static let namedHueCases = [
        DesignSystemSourceScanner.SourceScanCase(
            source: ".foregroundStyle(.red)",
            expectedLineNumbers: [1]
        ),
        DesignSystemSourceScanner.SourceScanCase(source: "Color.red", expectedLineNumbers: [1]),
        DesignSystemSourceScanner.SourceScanCase(
            source: "let colors = [.red]",
            expectedLineNumbers: [1]
        ),
        DesignSystemSourceScanner.SourceScanCase(source: "let red = 1", expectedLineNumbers: []),
        DesignSystemSourceScanner.SourceScanCase(source: "case red", expectedLineNumbers: []),
        DesignSystemSourceScanner.SourceScanCase(
            source: "let preferred = 1",
            expectedLineNumbers: []
        ),
        DesignSystemSourceScanner.SourceScanCase(source: "case .red:", expectedLineNumbers: []),
        DesignSystemSourceScanner.SourceScanCase(
            source: "PaletteAction(.red)",
            expectedLineNumbers: []
        ),
    ]

    /// 尺寸分類的十六種詞法情境，保留規格來源文字與獨立指定的預期行號
    private static let sizeClassCases = [
        DesignSystemSourceScanner.SourceScanCase(
            source: #"@Environment(\.horizontalSizeClass) private var horizontalSizeClass"#,
            expectedLineNumbers: [1]
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: #".environment(\.verticalSizeClass, .regular)"#,
            expectedLineNumbers: [1]
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: """
                extension EnvironmentValues {
                    var isRegular: Bool {
                        horizontalSizeClass == .regular
                    }
                }
                """,
            expectedLineNumbers: [3]
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: "horizontalSizeClass // design-system-scan-exempt: reason",
            expectedLineNumbers: [1]
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source:
                #"@Environment(\.verticalSizeClass) private var verticalSizeClass // design-system-scan-exempt: reason"#,
            expectedLineNumbers: [1]
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: #"let pair = ("\\", horizontalSizeClass)"#,
            expectedLineNumbers: [1]
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: #"let pair = ("\"", horizontalSizeClass)"#,
            expectedLineNumbers: [1]
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: #"let separator = "\\""#,
            expectedLineNumbers: []
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: "horizontalSizeClass/* note */as Any",
            expectedLineNumbers: [1]
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: "/* horizontalSizeClass */",
            expectedLineNumbers: []
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: "let text = \"\"\"\n\\\"\"\"\n\"\"\"\nlet value = horizontalSizeClass",
            expectedLineNumbers: [4]
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: "let text = \"\"\"\nhorizontalSizeClass\n\"\"\"",
            expectedLineNumbers: []
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: "let pair = (\"\u{0301}\", horizontalSizeClass)",
            expectedLineNumbers: [1]
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: "// horizontalSizeClass",
            expectedLineNumbers: []
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: #""horizontalSizeClass""#,
            expectedLineNumbers: []
        ),
        DesignSystemSourceScanner.SourceScanCase(
            source: #"@Environment(\.blLayoutClass) private var layoutClass"#,
            expectedLineNumbers: []
        ),
    ]

    /// 驗證規則三的值位置色相引用會回報行號，非值位置與識別字則通過分類
    ///
    /// - Parameter scenario: 原始碼片段與獨立指定的預期違規行號
    @Test(arguments: Self.namedHueCases)
    func namedHueTokenPattern_值位置與非值位置的色相名稱_分類結果符合預期(
        scenario: DesignSystemSourceScanner.SourceScanCase
    ) {
        // Given
        let source = scenario.source

        // When
        let lineNumbers = DesignSystemSourceScanner.violatingLineNumbers(
            in: source,
            matching: DesignSystemSourcePatterns.namedHueTokenPattern,
            shouldHonorExemptions: true
        )

        // Then
        #expect(lineNumbers == scenario.expectedLineNumbers, "原始碼片段：\(scenario.source)")
    }

    // spectra-scenario: design-system-hygiene / Matching text in comments and strings is not reported
    /// 驗證規則十一的分類結果與規格範例表各列相符：註解或字串結束之後的引用，以及帶豁免標記的引用都回報，註解與字串內容不回報
    ///
    /// - Parameter scenario: 原始碼片段與獨立指定的預期違規行號
    @Test(arguments: Self.sizeClassCases)
    func sizeClassViolations_規格範例表各列_分類結果符合預期(scenario: DesignSystemSourceScanner.SourceScanCase) {
        // Given
        let source = scenario.source

        // When
        let lineNumbers = DesignSystemSourceScanner.sizeClassViolations(in: source)

        // Then
        #expect(lineNumbers == scenario.expectedLineNumbers, "原始碼片段：\(scenario.source)")
    }

    /// 驗證產品程式碼目錄能掃到 Swift 檔案，避免目錄解析錯誤時因掃描結果為空而通過
    ///
    /// - Throws: 掃描檔案失敗時丟出錯誤
    @Test
    func productionRoot_掃描產品程式碼_取得非空檔案清單() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let files = try SwiftSourceFiles.swiftFiles(under: root)

        // Then
        #expect(
            !files.isEmpty,
            "掃描到 0 個 Swift 檔案，productionRoot 疑似解析錯誤：\(DesignSystemSourceScanner.productionRoot.path)"
        )
    }

    /// 驗證產品程式碼只透過 `CurrencyDisplayName` 查找幣別名稱，其他位置不得重新建立查表
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func currencyLookupViolations_查找幣別名稱_僅使用唯一入口() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let violations = try DesignSystemSourceScanner.currencyLookupViolations(under: root)

        // Then
        #expect(
            violations.isEmpty,
            "\(DesignSystemSourceScanner.currencyLookupFailureMessage(violations))"
        )
    }

    /// 驗證產品程式碼只透過 `AppLanguage` 判斷語言，其他位置不得自行以 locale 推導
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func languageDerivationViolations_推導語言_僅使用唯一入口() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let violations = try DesignSystemSourceScanner.languageDerivationViolations(under: root)

        // Then
        #expect(
            violations.isEmpty,
            "\(DesignSystemSourceScanner.languageDerivationFailureMessage(violations))"
        )
    }

    // spectra-scenario: design-system-color-contrast / Secondary informational text uses the palette, not the system value
    /// 驗證規則一的資訊性文字沒有直接使用系統次要色，應改用 `.blSecondaryLabel`
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func findViolations_設定資訊性文字色彩_使用設計系統次要色() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let violations = try DesignSystemSourceScanner.findViolations(
            under: root,
            matching: DesignSystemSourcePatterns.secondaryColorPattern
        )

        // Then
        #expect(
            violations.isEmpty,
            "以下位置直接使用系統次要色於文字，應改用 `.blSecondaryLabel`：\(DesignSystemSourceScanner.describe(violations))"
        )
    }

    // spectra-scenario: color-system-foundation / Named system colors are not used in place of palette colors
    // spectra-scenario: color-system-foundation / Custom components take accent from LeoKit or the palette
    /// 驗證規則二沒有直接使用系統強調色，應改用色盤的 `.blAccent`
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func findViolations_使用強調色_經由色盤取用() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let violations = try DesignSystemSourceScanner.findViolations(
            under: root,
            matching: DesignSystemSourcePatterns.accentColorPattern
        )

        // Then
        #expect(
            violations.isEmpty,
            "以下位置直接使用系統強調色，應改用 `.blAccent`：\(DesignSystemSourceScanner.describe(violations))"
        )
    }

    // spectra-scenario: color-system-foundation / Named system colors are not used in place of palette colors
    // spectra-scenario: color-system-foundation / Custom components take accent from LeoKit or the palette
    /// 驗證規則三沒有直接使用具名系統色相字面值，應改用對應的 `bl` 前綴色盤成員
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func findViolations_使用具名系統色相_經由色盤取用() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let violations = try DesignSystemSourceScanner.findViolations(
            under: root,
            matching: DesignSystemSourcePatterns.namedHueTokenPattern
        )

        // Then
        #expect(
            violations.isEmpty,
            "以下位置直接使用系統色相字面值，應改用對應的 `bl` 前綴色盤成員，例如 `.blRed`：\(DesignSystemSourceScanner.describe(violations))"
        )
    }

    // spectra-scenario: color-system-foundation / System color APIs appear only in the palette
    // spectra-scenario: color-system-foundation / A screen that has adopted LeoKit
    // spectra-scenario: color-system-foundation / Custom components take accent from LeoKit or the palette
    /// 驗證規則四的系統取色介面只出現在色盤檔 `Color+Semantic.swift`，其他檔案不呼叫
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func findViolations_呼叫系統取色介面_僅出現在色盤() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let violations = try DesignSystemSourceScanner.findViolations(
            under: root,
            matching: DesignSystemSourcePatterns.systemColorAPIPattern,
            excludingFilesNamed: ["Color+Semantic.swift"]
        )

        // Then
        #expect(
            violations.isEmpty,
            "以下位置在色盤檔之外呼叫系統取色介面，應於 `Color+Semantic.swift` 新增 `bl` 成員後以 `.blX` 取用：\(DesignSystemSourceScanner.describe(violations))"
        )
    }

    // spectra-scenario: color-system-foundation / Raw color construction does not exist outside the palette
    // spectra-scenario: color-system-foundation / Custom components take accent from LeoKit or the palette
    /// 驗證規則五只有色盤檔從原始分量建構色彩，其他檔案不得這麼做
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func findViolations_從原始分量建構色彩_僅出現在色盤() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let violations = try DesignSystemSourceScanner.findViolations(
            under: root,
            matching: DesignSystemSourcePatterns.rawConstructionPattern,
            excludingFilesNamed: ["Color+Semantic.swift"]
        )

        // Then
        #expect(
            violations.isEmpty,
            "以下位置在色盤檔之外從原始分量建構色彩，語意色一律改經色盤的系統取色介面：\(DesignSystemSourceScanner.describe(violations))"
        )
    }

    /// 驗證規則六的 `colorScheme` 環境宣告只出現在 `BLCardShadow.swift`
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func findViolations_宣告外觀環境依賴_僅出現在卡片陰影() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let violations = try DesignSystemSourceScanner.findViolations(
            under: root,
            matching: DesignSystemSourcePatterns.colorSchemeDeclarationPattern,
            excludingFilesNamed: ["BLCardShadow.swift"]
        )

        // Then
        #expect(
            violations.isEmpty,
            "以下位置宣告了外觀環境依賴，僅卡片陰影修飾子真正讀取此值，其餘宣告應移除：\(DesignSystemSourceScanner.describe(violations))"
        )
    }

    // spectra-scenario: color-system-foundation / Raw color construction does not exist outside the palette
    /// 驗證規則七的十六進位顏色建構子已全庫移除，沒有任何引用
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func findViolations_使用十六進位顏色建構子_不存在引用() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let violations = try DesignSystemSourceScanner.findViolations(
            under: root,
            matching: DesignSystemSourcePatterns.hexInitializerPattern
        )

        // Then
        #expect(
            violations.isEmpty,
            "以下位置仍存在十六進位顏色建構子，該建構子應已完全移除：\(DesignSystemSourceScanner.describe(violations))"
        )
    }

    // spectra-scenario: design-system-hygiene / An exemption without a reason fails
    // spectra-scenario: design-system-hygiene / Active exemptions are always visible
    /// 驗證規則八的豁免標記都附有非空理由，未附理由的標記會使測試失敗，並印出目前全部有效豁免與筆數
    ///
    /// - Throws: 原始檔掃描失敗時丟出錯誤
    @Test
    func findExemptionMarkers_使用豁免標記_附有非空理由() throws {
        // Given
        let root = DesignSystemSourceScanner.productionRoot

        // When
        let markers = try DesignSystemSourceScanner.findExemptionMarkers(under: root)
        print(DesignSystemSourceScanner.describeExemptions(markers))
        let emptyReasonMarkers = markers.filter { $0.reason.isEmpty }

        // Then
        #expect(
            emptyReasonMarkers.isEmpty,
            "以下豁免標記未附理由，具名豁免標記必須帶非空理由：\(DesignSystemSourceScanner.describe(emptyReasonMarkers.map(\.violation)))"
        )
    }

    // spectra-scenario: design-system-hygiene / A bypass introduced later fails the scan
    /// 驗證新增的檔案繞過既有入口時，掃描回報相對路徑與行號，失敗訊息指出該改用的入口
    ///
    /// - Throws: 暫存目錄無法建立或原始檔讀取失敗時丟出錯誤
    @Test
    func findViolations_檔案繞過既有入口_回報位置與替代寫法() throws {
        // Given
        let root = try makeSourceRoot(files: [
            "Features/Sample/SampleView.swift": """
                let locale: Locale
                let name = locale.localizedString(forCurrencyCode: "TWD")
                let code = locale.language.languageCode?.identifier
                """,
        ])
        defer { try? FileManager.default.removeItem(at: root) }  // 暫存目錄清不掉不影響結果

        // When
        let currency = try DesignSystemSourceScanner.currencyLookupViolations(under: root)
        let language = try DesignSystemSourceScanner.languageDerivationViolations(under: root)
        let currencyMessage = DesignSystemSourceScanner.currencyLookupFailureMessage(currency)
        let languageMessage = DesignSystemSourceScanner.languageDerivationFailureMessage(language)

        // Then
        #expect(currency.map(\.file) == ["Features/Sample/SampleView.swift"])
        #expect(currency.map(\.line) == [2])
        #expect(language.map(\.file) == ["Features/Sample/SampleView.swift"])
        #expect(language.map(\.line) == [3])
        #expect(currencyMessage.contains("Features/Sample/SampleView.swift:2"))
        #expect(currencyMessage.contains("`CurrencyDisplayName.localizedName(code:locale:)`"))
        #expect(languageMessage.contains("Features/Sample/SampleView.swift:3"))
        #expect(languageMessage.contains("`AppLanguage(locale:)`"))
    }

    // spectra-scenario: design-system-hygiene / An exemption without a reason fails
    /// 驗證冒號後只有空白的豁免標記回報檔案與行號，理由是空字串
    ///
    /// - Throws: 暫存目錄無法建立或原始檔讀取失敗時丟出錯誤
    @Test
    func findExemptionMarkers_標記沒有理由_回報位置與空理由() throws {
        // Given
        let root = try makeSourceRoot(files: [
            "Views/Missing.swift": """
                import SwiftUI
                let tint = Color.red // design-system-scan-exempt:\u{20}\u{20}
                """,
        ])
        defer { try? FileManager.default.removeItem(at: root) }  // 暫存目錄清不掉不影響結果

        // When
        let markers = try DesignSystemSourceScanner.findExemptionMarkers(under: root)

        // Then
        #expect(markers.map(\.violation.file) == ["Views/Missing.swift"])
        #expect(markers.map(\.violation.line) == [2])
        #expect(markers.map(\.reason) == [""])
    }

    // spectra-scenario: design-system-hygiene / Active exemptions are always visible
    /// 驗證掃描輸出列出筆數與每一筆豁免的檔案、行號與理由，沒有理由的也列出
    ///
    /// - Throws: 暫存目錄無法建立或原始檔讀取失敗時丟出錯誤
    @Test
    func describeExemptions_有與沒有理由的標記_逐筆列出() throws {
        // Given
        let root = try makeSourceRoot(files: [
            "Views/Missing.swift": "let tint = Color.red // design-system-scan-exempt:",
            "Views/Reasoned.swift": """
                import SwiftUI
                let tint = Color.red // design-system-scan-exempt: 系統元件只接受具名色
                """,
        ])
        defer { try? FileManager.default.removeItem(at: root) }  // 暫存目錄清不掉不影響結果

        // When
        let markers = try DesignSystemSourceScanner.findExemptionMarkers(under: root)
        let output = DesignSystemSourceScanner.describeExemptions(markers)

        // Then
        #expect(
            output == """
                目前有效豁免 2 筆
                Views/Missing.swift:1，理由：(無理由)
                Views/Reasoned.swift:2，理由：系統元件只接受具名色
                """
        )
    }
}

// MARK: - Private Method

private extension DesignSystemSourceScanTests {

    /// 在新的暫存目錄寫入指定的原始檔
    ///
    /// - Parameter files: 以相對路徑為鍵的檔案內容
    /// - Returns: 暫存目錄，呼叫端結束時刪除
    /// - Throws: 無法建立目錄或寫入檔案時丟出錯誤
    func makeSourceRoot(files: [String: String]) throws -> URL {
        let root = FileManager.default.temporaryDirectory.appending(
            path: "DesignSystemSourceScan-\(UUID().uuidString)",
            directoryHint: .isDirectory
        )
        for (path, source) in files {
            let file = root.appending(path: path)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try source.write(to: file, atomically: true, encoding: .utf8)
        }
        return root
    }
}
