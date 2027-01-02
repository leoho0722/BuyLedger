//
//  UITestConventionScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/15.
//

import Foundation
import Testing

/// `UITestConventionScanner` 的單元測試，以掃描正式 UI 測試 target 與合成樣本守門 UI 測試規範
struct UITestConventionScanTests {

    // MARK: - Properties

    /// UI 測試 target 的原始碼，同一次測試執行只讀取與處理一次
    private static let uiSources = Result {
        try SwiftSourceSnapshot(iosPath: "BuyLedgerUITests", process: StrippedSwiftSource.init)
    }

    /// 驗證 `Tests/` 下的測試檔檔名只使用 `UITests` 或 `TestSupport` 後綴，列名的例外除外
    ///
    /// - Throws: 列舉 UI 測試目錄或讀取原始碼失敗時丟出
    /// - Note: 例外檔名見 `UITestConventionScanner` 的 `namingExceptions`
    @Test
    func scanNaming_UI測試Tests目錄_檔名只允許UITests與TestSupport後綴() throws {
        // Given
        let scanner = UITestConventionScanner(sources: try Self.uiSources.get())

        // When
        let report = scanner.scan(.naming)

        // Then
        #expect(report.fileCount > 0, "UI 測試 target 沒有 .swift 檔可掃描")
        #expect(
            report.violations.isEmpty,
            "UI 測試檔名違規：\(scanner.describe(report.violations))"
        )
    }

    /// 驗證 UI 測試 target 內沒有 `@discardableResult` 修飾且回傳 `Bool` 的函式
    ///
    /// - Throws: 列舉 UI 測試目錄或讀取原始碼失敗時丟出
    /// - Note: 比對範圍為整個宣告直到左大括號，因為簽章常跨多行
    @Test
    func scanDiscardableBool_UI測試target_不含回傳Bool的可丟棄函式() throws {
        // Given
        let scanner = UITestConventionScanner(sources: try Self.uiSources.get())

        // When
        let report = scanner.scan(.discardableBool)

        // Then
        #expect(report.fileCount > 0, "UI 測試 target 沒有 .swift 檔可掃描")
        #expect(
            report.violations.isEmpty,
            "可丟棄的 Bool 函式違規：\(scanner.describe(report.violations))"
        )
    }

    /// 驗證 Support、Screens 與 `*TestSupport.swift` 沒有呼叫非拋錯的失敗出口，診斷檔除外
    ///
    /// - Throws: 列舉 UI 測試目錄或讀取原始碼失敗時丟出
    @Test
    func scanFailureExit_Support與Screens與TestSupport_不呼叫非拋錯出口() throws {
        // Given
        let scanner = UITestConventionScanner(sources: try Self.uiSources.get())

        // When
        let report = scanner.scan(.failureExit)

        // Then
        #expect(report.fileCount > 0, "失敗出口掃描範圍內沒有 .swift 檔可掃描")
        #expect(
            report.violations.isEmpty,
            "非拋錯失敗出口違規：\(scanner.describe(report.violations))"
        )
    }

    /// 驗證掃描器對合成樣本的判斷與案例一致：命中的位置與預期位置完全相同，預期無違規的樣本不回報
    ///
    /// - Parameter scenario: 一筆自我測試案例，含規則、檔案路徑、樣本與預期位置
    @Test(arguments: Scenario.all)
    func violations_合成樣本_命中位置與預期一致(scenario: Scenario) {
        // Given
        let rule = scenario.rule
        let relativePath = scenario.relativePath
        let source = scenario.source
        let scanner = UITestConventionScanner(sources: SwiftSourceSnapshot())

        // When
        let findings = scanner.violations(
            for: rule,
            relativePath: relativePath,
            source: source
        )

        // Then
        #expect(
            findings.map(\.location) == scenario.expectedLocations,
            "\(scenario.name) 命中位置不符：\(scanner.describe(findings))"
        )
    }
}

// MARK: - Nested Types

extension UITestConventionScanTests {

    /// 一筆掃描器自我測試案例
    struct Scenario: Sendable {

        /// 全部自我測試案例
        static let all: [Scenario] = namingCases + discardableBoolCases + failureExitCases

        /// 檔名規則的案例：舊後綴被拒、列名的例外不回報、合法後綴通過、非 Tests 目錄不在範圍
        private static let namingCases: [Scenario] = [
            Scenario(
                name: "舊後綴檔名被拒並列出檔名",
                rule: .naming,
                relativePath: "Tests/Orders/Filters/OrderFilterSheetTests.swift",
                source: "",
                expectedLocations: ["Tests/Orders/Filters/OrderFilterSheetTests.swift:1"]
            ),
            Scenario(
                name: "效能測試例外檔名不回報",
                rule: .naming,
                relativePath: "Tests/Performance/LaunchPerformanceTests.swift",
                source: "",
                expectedLocations: []
            ),
            Scenario(
                name: "純值自我檢查例外檔名不回報",
                rule: .naming,
                relativePath: "Tests/Navigation/AdaptiveLayoutCheckCounterexampleTests.swift",
                source: "",
                expectedLocations: []
            ),
            Scenario(
                name: "UITests 後綴通過",
                rule: .naming,
                relativePath: "Tests/Orders/Filters/OrderFilterSheetUITests.swift",
                source: "",
                expectedLocations: []
            ),
            Scenario(
                name: "TestSupport 後綴通過",
                rule: .naming,
                relativePath: "Tests/Orders/Filters/OrdersUITestSupport.swift",
                source: "",
                expectedLocations: []
            ),
            Scenario(
                name: "非 Tests 目錄的檔名不在範圍",
                rule: .naming,
                relativePath: "Support/OrderFilterSheetTests.swift",
                source: "",
                expectedLocations: []
            ),
        ]

        /// `@discardableResult` 規則的案例：多行與單行的 Bool 函式被拒，Page Object 回傳與註解內的文字不回報
        private static let discardableBoolCases: [Scenario] = [
            Scenario(
                name: "多行簽章的 @discardableResult Bool 函式被拒並列出宣告行",
                rule: .discardableBool,
                relativePath: "Support/Example.swift",
                source: #"""
                extension XCUIApplication {
                    @discardableResult
                    func waitUntilReady(
                        timeout: TimeInterval,
                        file: StaticString = #filePath,
                        line: UInt = #line
                    ) throws(UITestError) -> Bool {
                        true
                    }
                }
                """#,
                expectedLocations: ["Support/Example.swift:2"]
            ),
            Scenario(
                name: "單行簽章的 @discardableResult Bool 函式被拒",
                rule: .discardableBool,
                relativePath: "Support/Example.swift",
                source: #"""
                @discardableResult
                func isReady() -> Bool {
                    true
                }
                """#,
                expectedLocations: ["Support/Example.swift:1"]
            ),
            Scenario(
                name: "回傳 Page Object 的 @discardableResult 不回報",
                rule: .discardableBool,
                relativePath: "Screens/Orders/OrdersScreen.swift",
                source: #"""
                @discardableResult
                func tapAddOrder(
                    file: StaticString = #filePath,
                    line: UInt = #line
                ) throws(UITestError) -> OrderEditScreen {
                    OrderEditScreen()
                }
                """#,
                expectedLocations: []
            ),
            Scenario(
                name: "註解中的 @discardableResult 不回報",
                rule: .discardableBool,
                relativePath: "Support/Example.swift",
                source: #"""
                // @discardableResult
                func isReady() -> Bool {
                    true
                }
                """#,
                expectedLocations: []
            ),
            Scenario(
                name: "沒有 @discardableResult 的 Bool 函式不回報",
                rule: .discardableBool,
                relativePath: "Support/Example.swift",
                source: #"""
                func isReady() -> Bool {
                    true
                }
                """#,
                expectedLocations: []
            ),
        ]

        /// 失敗出口規則的案例：Page Object、Support 與 TestSupport 的非拋錯呼叫被拒，拋錯路徑、註解、字串與診斷檔不回報
        private static let failureExitCases: [Scenario] = [
            Scenario(
                name: "Page Object 呼叫非拋錯出口被拒並列出行號",
                rule: .failureExit,
                relativePath: "Screens/Orders/OrdersScreen.swift",
                source: #"""
                final class Example {
                    func waitForRow(in app: XCUIApplication) {
                        app.failWithDiagnostics("probe")
                    }
                }
                """#,
                expectedLocations: ["Screens/Orders/OrdersScreen.swift:3"]
            ),
            Scenario(
                name: "Support 呼叫 XCTFail 被拒",
                rule: .failureExit,
                relativePath: "Support/Polling.swift",
                source: #"XCTFail("probe")"#,
                expectedLocations: ["Support/Polling.swift:1"]
            ),
            Scenario(
                name: "TestSupport 呼叫 XCTAssert 被拒",
                rule: .failureExit,
                relativePath: "Tests/Orders/Filters/OrdersUITestSupport.swift",
                source: #"XCTAssertTrue(flag, "probe")"#,
                expectedLocations: ["Tests/Orders/Filters/OrdersUITestSupport.swift:1"]
            ),
            Scenario(
                name: "拋錯的 stopWithDiagnostics 不回報",
                rule: .failureExit,
                relativePath: "Screens/Orders/OrdersScreen.swift",
                source: #"try app.stopWithDiagnostics("probe")"#,
                expectedLocations: []
            ),
            Scenario(
                name: "註解與字串中的失敗出口不回報",
                rule: .failureExit,
                relativePath: "Screens/Orders/OrdersScreen.swift",
                source: #"""
                // XCTAssertTrue(flag)
                let message = "failWithDiagnostics(in: app, probe)"
                """#,
                expectedLocations: []
            ),
            Scenario(
                name: "診斷檔自身的 XCTFail 不回報",
                rule: .failureExit,
                relativePath: "Support/XCUIApplication+Diagnostics.swift",
                source: #"XCTFail(message, file: file, line: line)"#,
                expectedLocations: []
            ),
            Scenario(
                name: "一般測試檔的 XCTAssert 不在失敗出口範圍",
                rule: .failureExit,
                relativePath: "Tests/Insights/InsightsUITests.swift",
                source: #"XCTAssertEqual(value, 1)"#,
                expectedLocations: []
            ),
        ]

        /// 案例名稱，出現在失敗訊息中
        let name: String

        /// 套用的守門規則
        let rule: UITestConventionScanner.Rule

        /// 合成檔案相對於 UI target 根目錄的路徑
        let relativePath: String

        /// 合成的原始碼
        let source: String

        /// 預期的違規位置，格式為 `相對路徑:行號`；空陣列表示不應回報任何違規
        let expectedLocations: [String]
    }
}
