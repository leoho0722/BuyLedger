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

    // spectra-scenario: leokit-adoption / A literal padding
    // spectra-scenario: color-system-foundation / A screen that has adopted LeoKit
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

    // spectra-scenario: leokit-adoption / The customers screen adopts LeoKit
    /// 驗證使用 LeoKit 的檔案都不在例外清單，套用後不會因為還留著一個數值就一直列為例外
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test("使用 LeoKit 的檔案不可以列為例外")
    func makePendingAdoptions_使用LeoKit的檔案_都不在清單() throws {
        // Given
        let adopted = try SwiftSourceFiles.strippedSources(under: featuresRoot)
            .filter { $0.value.contains("import LeoKit") }
            .keys

        // When
        let exceptions = VisualTokenException.makePendingAdoptions().map(\.file)

        // Then
        #expect(adopted.contains("Customers/Presentation/Root/CustomerListRow.swift"))
        #expect(exceptions.filter(adopted.contains).isEmpty)
        #expect(exceptions.filter { $0.hasPrefix("Customers/") }.isEmpty)
    }

    /// 驗證目錄內沒有 Swift 檔時失敗，不會當成沒有違規
    ///
    /// - Throws: 測試目錄無法建立時丟出錯誤
    @Test("空目錄不可以通過")
    func findViolations_目錄沒有Swift檔_丟出錯誤() throws {
        // Given
        let root = FileManager.default.temporaryDirectory
            .appending(path: "VisualTokenScan-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }  // 暫存目錄清不掉不影響結果

        // When / Then
        #expect(throws: VisualTokenScanError.noSources(root.path())) {
            try VisualTokenScanner(root: root).findViolations()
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
            (".padding(.top, isFirst ? 0 : LKSpacing.spacing8)", .padding),
            (".padding(isWide\n    ? LKSpacing.spacing16\n    : 8)", .padding),
            (".padding(LKSpacing.spacing16 + 3)", .padding),
            (".padding(CGFloat(13))", .padding),
            (".safeAreaPadding(13)", .padding),
            (".contentMargins(.horizontal, 16, for: .scrollContent)", .padding),
            (".listRowInsets(.all, 0)", .padding),
            ("EdgeInsets(top: LKSpacing.spacing8, leading: 0)", .padding),
            ("VStack(alignment: .leading, spacing: 0) {", .spacing),
            ("Grid(horizontalSpacing: 6) {", .spacing),
            ("VStack(spacing: isCompact ? LKSpacing.spacing4 : 8) {", .spacing),
            ("VStack(spacing: index == 0 ? LKSpacing.spacing4 : 8) {", .spacing),
            ("let spacing: CGFloat = 8", .spacing),
            ("var spacing: CGFloat? = 8", .spacing),
            ("let cornerRadius: Int = 12", .cornerRadius),
            ("Spacer(minLength: 0)", .spacing),
            (".lineSpacing(4)", .spacing),
            (".cornerRadius(8)", .cornerRadius),
            ("content.cornerRadius(8)", .cornerRadius),
            ("UnevenRoundedRectangle(topLeadingRadius: 8)", .cornerRadius),
            ("RoundedRectangle(cornerRadius: 4, style: .continuous)", .cornerRadius),
            (".font(.system(size: 13, weight: .bold))", .fontSize),
            (".font(.system(size: isLarge ? 20 : 13))", .fontSize),
            (".font(.custom(name, size: 13))", .fontSize),
            ("Color(red: 1, green: 0, blue: 0)", .color),
            ("Color(.sRGB, red: 1, green: 0, blue: 0)", .color),
            ("SwiftUI.Color(red: 1, green: 0, blue: 0)", .color),
            ("Color.init(red: 1, green: 0, blue: 0)", .color),
            ("UIColor(white: 0.5, alpha: 1)", .color),
            ("UIColor(displayP3Red: 1, green: 0, blue: 0, alpha: 1)", .color),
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
            ".font(.system(size: diameter * 0.4))",
            ".padding(.top, isFirst ? LKSpacing.spacing0 : LKSpacing.spacing8)",
            ".padding(.top, index == 0 ? LKSpacing.spacing0 : LKSpacing.spacing8)",
            ".padding(.top, index == count - 1 ? LKSpacing.spacing0 : LKSpacing.spacing8)",
            ".padding(.top, count - 1 == index ? LKSpacing.spacing0 : LKSpacing.spacing8)",
            ".padding(.top, count - 1 - offset == index ? LKSpacing.spacing0 : LKSpacing.spacing8)",
            "let spacing: CGFloat? = nil",
            "Spacer(minLength: LKSpacing.spacing8)",
            "EdgeInsets(top: LKSpacing.spacing8, leading: LKSpacing.spacing16)",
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

// MARK: - Private Computed Properties

private extension VisualTokenScanTests {

    /// 各功能的畫面所在的目錄
    var featuresRoot: URL {
        DesignSystemSourceScanner.productionRoot.appending(path: "Features")
    }
}
