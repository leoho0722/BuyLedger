//
//  VisualTokenScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

/// 守住「畫面的顏色、字級、間距、內距與圓角只來自 token」
struct VisualTokenScanTests {

    // MARK: - Properties

    /// 各功能的畫面所在的目錄
    private var featuresRoot: URL {
        DesignSystemSourceScanner.productionRoot.appending(path: "Features")
    }

    // spectra-scenario: leokit-adoption / A literal padding
    // spectra-scenario: leokit-adoption / The customers screen adopts LeoKit
    /// 驗證沒有列為例外的畫面都沒有寫死視覺數值，失敗時指出檔案與行號
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test("沒有列為例外的畫面都使用 token")
    func findViolations_沒有列為例外的畫面_沒有寫死的視覺數值() throws {
        // Given
        let exceptions = VisualTokenException.makePendingAdoptions()

        // When
        let violations = try VisualTokenScanner(root: featuresRoot)
            .findViolations()
            .filter { violation in !exceptions.contains { $0.file == violation.file } }

        // Then
        #expect(violations.isEmpty, "改用 LeoKit 或 App 設計系統的 token：\(violations)")
    }

    /// 驗證每個例外都還有寫死的數值，已經改用 token 的檔案要從清單移除
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test("例外的檔案都還有寫死的視覺數值")
    func makePendingAdoptions_每個例外_檔案存在且仍有寫死的數值() throws {
        // Given
        let exceptions = VisualTokenException.makePendingAdoptions()

        // When
        let files = Set(try VisualTokenScanner(root: featuresRoot).findViolations().map(\.file))

        // Then
        for exception in exceptions {
            #expect(files.contains(exception.file), "可以從例外移除：\(exception.file)")
            #expect(!exception.reason.isEmpty)
            #expect(!exception.removedBy.isEmpty)
        }
    }

    /// 驗證每種寫死的寫法都會被找到，並回報所在的行號與規則
    ///
    /// - Parameter scenario: 原始碼片段與預期的規則
    /// - Throws: 規則的正規表示式無法解析時丟出錯誤
    @Test(
        "寫死的顏色、字級、內距、間距與圓角",
        arguments: [
            (".padding(13)", .padding),
            (".padding(.horizontal, 13)", .padding),
            (".padding([.top, .leading], 0.5)", .padding),
            (".padding(\n    .top,\n    -4\n)", .padding),
            ("VStack(alignment: .leading, spacing: 0) {", .spacing),
            ("Grid(horizontalSpacing: 6) {", .spacing),
            (".cornerRadius(8)", .cornerRadius),
            ("RoundedRectangle(cornerRadius: 4, style: .continuous)", .cornerRadius),
            (".font(.system(size: 13, weight: .bold))", .fontSize),
            ("Color(red: 1, green: 0, blue: 0)", .color),
            ("Color(.sRGB, red: 1, green: 0, blue: 0)", .color),
            ("UIColor(white: 0.5, alpha: 1)", .color),
        ] as [(source: String, rule: VisualTokenRule)]
    )
    func findViolations_寫死的數值_回報行號與規則(
        scenario: (source: String, rule: VisualTokenRule)
    ) throws {
        // Given
        let source = "Text(title)\n" + scenario.source

        // When
        let violations = try VisualTokenScanner(root: featuresRoot)
            .findViolations(in: source, file: "Sample.swift")

        // Then
        #expect(
            violations == [
                VisualTokenViolation(file: "Sample.swift", line: 2, rule: scenario.rule),
            ]
        )
    }

    // spectra-scenario: leokit-adoption / A token value
    /// 驗證使用 token、變數或沒有指定數值的寫法都不算違規
    ///
    /// - Parameter source: 原始碼片段
    /// - Throws: 規則的正規表示式無法解析時丟出錯誤
    @Test(
        "使用 token 的寫法",
        arguments: [
            ".padding(LKSpacing.spacing16)",
            ".padding(.horizontal, LKSpacing.spacing12)",
            ".padding()",
            ".padding(.top)",
            "HStack(spacing: LKSpacing.spacing8) {",
            "VStack(spacing: BLSpacing.small) {",
            "RoundedRectangle(cornerRadius: BLRadius.large)",
            ".font(.system(size: scaledSize))",
            ".foregroundStyle(LKColor.textPrimary)",
            "GridItem(.adaptive(minimum: 240, maximum: 360))",
        ]
    )
    func findViolations_使用Token_沒有違規(source: String) throws {
        // Given
        let scanner = VisualTokenScanner(root: featuresRoot)

        // When
        let violations = try scanner.findViolations(in: source, file: "Sample.swift")

        // Then
        #expect(violations.isEmpty)
    }
}
