//
//  DependencyConventionScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/28.
//

import Foundation
import Testing

/// 依賴規範的單元測試，以掃描 App、單元測試與 UI 測試原始碼守住依賴注入邊界
struct DependencyConventionScanTests {

    // MARK: - Properties

    /// 直接移除的套件 repository 名稱；它們帶進來的間接套件可能還有別的套件要用，不列
    private static let removedPackages = ["swift-composable-architecture", "swift-dependencies"]

    /// 取得 `apps/ios` 的位置
    private let paths = TestPaths()

    // spectra-scenario: analytics-trend-comparison / Views do not read the current date
    // spectra-scenario: app-layer-boundaries / Scanning for the framework
    // spectra-scenario: app-layer-boundaries / Scanning for the dependency package
    /// 驗證 `apps/ios` 底下的現行程式碼不違反任何依賴規範，違規時逐筆列出檔案、行號與原因
    ///
    /// - Parameter rule: 要掃描的依賴規則
    /// - Throws: 根目錄不存在或不是目錄時丟 `DependencyScanError.sourceRootNotFound(path:)`；檔案不在
    ///   根目錄下時丟 `DependencyScanError.sourceFileOutsideRoot(path:)`；沒有適用檔案時丟
    ///   `DependencyScanError.noApplicableSourceFiles(rule:)`；子規則沒有適用檔案時丟
    ///   `DependencyScanError.noApplicableSubruleFiles(rule:subrule:)`；讀檔失敗時丟
    ///   `SwiftSourceError`
    @Test(arguments: DependencyScanRule.allCases)
    func scan_每條規則掃描現行程式碼_沒有違規(rule: DependencyScanRule) throws {
        // Given
        let scanner = DependencyConventionScanner()

        // When
        let violations = try scanner.scan(rule: rule)

        // Then
        #expect(
            violations.isEmpty,
            Comment(rawValue: violations.map(\.diagnostic).joined(separator: "\n"))
        )
    }

    // spectra-scenario: app-layer-boundaries / Scanning for the framework
    // spectra-scenario: app-layer-boundaries / Scanning for the dependency package
    /// 驗證 Xcode 專案沒有引用已移除的套件
    ///
    /// - Parameter package: 套件 repository 的名稱
    /// - Throws: 讀不到專案檔時丟出系統錯誤
    @Test(arguments: Self.removedPackages)
    func projectFile_已移除的套件_沒有引用(package: String) throws {
        // Given
        let projectURL = paths.iosRoot.appending(path: "BuyLedger.xcodeproj/project.xcproj")

        // When
        let project = try String(contentsOf: projectURL, encoding: .utf8)

        // Then
        #expect(project.contains("\"packages\""), "專案檔的格式改變，找不到套件清單")
        #expect(!project.contains(package), "Xcode 專案仍引用 \(package)")
    }

    // spectra-scenario: app-layer-boundaries / Scanning for the framework
    // spectra-scenario: app-layer-boundaries / Scanning for the dependency package
    /// 驗證套件版本的鎖定檔沒有留下已移除的套件；移除後沒有重新解析時會留下
    ///
    /// - Parameter package: 套件 repository 的名稱
    /// - Throws: 讀不到鎖定檔時丟出系統錯誤
    @Test(arguments: Self.removedPackages)
    func packageResolved_已移除的套件_沒有鎖定版本(package: String) throws {
        // Given
        let resolvedURL = paths.iosRoot.appending(
            path: "BuyLedger.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
        )

        // When
        let resolved = try String(contentsOf: resolvedURL, encoding: .utf8)

        // Then
        #expect(resolved.contains("\"pins\""), "鎖定檔的格式改變，找不到套件清單")
        #expect(!resolved.contains(package), "Package.resolved 仍鎖定 \(package)，需要重新解析套件")
    }

    // spectra-scenario: app-layer-boundaries / A missing source root fails rather than skips
    /// 驗證根目錄設錯時掃描失敗並指出路徑，不把未掃到檔案當作沒有違規
    ///
    /// - Throws: 掃描器未丟出 `DependencyScanError` 時由 `try #require` 丟出測試斷言錯誤
    @Test
    func scan_根目錄不存在_丟出缺少的路徑() throws {
        // Given
        var actualError: (any Error)?
        let missingPath = "/DependencyConventionScanTests-missing-root"
        let missingRoot = URL(fileURLWithPath: missingPath)
        let scanner = DependencyConventionScanner(
            roots: [DependencyScanRoot(url: missingRoot, sourceTree: .production)]
        )

        // When
        do {
            _ = try scanner.scan(rule: .removedFramework)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError as? DependencyScanError)
        var reportedPath: String?
        if case .sourceRootNotFound(let path) = error {
            reportedPath = path
        }
        #expect(reportedPath == "/DependencyConventionScanTests-missing-root")
    }

    /// 驗證根目錄內沒有可掃描的 Swift 檔時掃描失敗並指出規則，避免未執行的規則顯示通過
    ///
    /// - Throws: 找不到 App 正式程式碼根目錄，或掃描器未丟出 `DependencyScanError` 時由
    ///   `try #require` 丟出測試斷言錯誤
    @Test
    func scan_根目錄沒有適用檔案_回報規則() throws {
        // Given
        var actualError: (any Error)?
        let root = try #require(
            DependencyConventionScanner().roots.first { $0.sourceTree == .production }
        )
        let resourcesRoot = root.url.appending(path: "Resources")
        let scanner = DependencyConventionScanner(
            roots: [DependencyScanRoot(url: resourcesRoot, sourceTree: .production)]
        )

        // When
        do {
            _ = try scanner.scan(rule: .removedFramework)
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError as? DependencyScanError)
        var reportedRule: DependencyScanRule?
        if case .noApplicableSourceFiles(let rule) = error {
            reportedRule = rule
        }
        #expect(reportedRule == .removedFramework)
    }

    // spectra-scenario: app-layer-boundaries / Reading the system time outside the composition root fails the scan
    // spectra-scenario: app-layer-boundaries / A feature view that uses the database directly fails the scan
    // spectra-scenario: app-layer-boundaries / A service that depends on another service fails the scan
    /// 驗證違規案例只回報一筆，且檔案、行號、引用文字與原因都與案例指定的一致
    ///
    /// - Parameter scenario: 要送進掃描器的違規案例
    /// - Throws: 掃描器未回報違規時由 `try #require` 丟出錯誤
    @Test(arguments: Self.violationCases)
    func violations_違規案例_回報位置與原因(scenario: DependencyScanViolationCase) throws {
        // Given
        let file = DependencyScanFile(
            relativePath: scenario.relativePath,
            sourceTree: scenario.sourceTree,
            contents: scenario.source
        )

        // When
        let violations = DependencyConventionFileChecker(file: file).violations(of: scenario.rules)

        // Then
        let violation = try #require(violations.first)
        #expect(violations.count == 1, Comment(rawValue: scenario.name))
        #expect(violation.file == scenario.relativePath, Comment(rawValue: scenario.name))
        #expect(violation.line == scenario.expectedLine, Comment(rawValue: scenario.name))
        #expect(violation.reference == scenario.expectedReference, Comment(rawValue: scenario.name))
        #expect(violation.reason == scenario.expectedReason, Comment(rawValue: scenario.name))
    }

    // spectra-scenario: app-layer-boundaries / A service inside a feature's Data folder may use the database
    /// 驗證各規則的合規寫法，以及字串與註解內的規則文字，都不產生違規
    ///
    /// - Parameter scenario: 要送進掃描器的合規案例
    @Test(arguments: Self.passingCases)
    func violations_合規案例_不回報違規(scenario: DependencyScanPassingCase) {
        // Given
        let file = DependencyScanFile(
            relativePath: scenario.relativePath,
            sourceTree: scenario.sourceTree,
            contents: scenario.source
        )

        // When
        let violations = DependencyConventionFileChecker(file: file).violations(of: scenario.rules)

        // Then
        #expect(violations.isEmpty, Comment(rawValue: scenario.name))
    }
}

// MARK: - Private Method

private extension DependencyConventionScanTests {

    /// 每個依賴規則的違規案例
    static var violationCases: [DependencyScanViolationCase] {
        DependencyConventionFrameworkCases().frameworkViolationCases
            + DependencyConventionBoundaryCases().boundaryViolationCases
            + DependencyConventionContainerCases().sharedContainerViolationCases
            + DependencyConventionContainerCases().appModelContainerViolationCases
            + DependencyConventionSystemValueCases().systemValueViolationCases
    }

    /// 每個依賴規則的合規案例
    static var passingCases: [DependencyScanPassingCase] {
        DependencyConventionFrameworkCases().frameworkPassingCases
            + DependencyConventionBoundaryCases().boundaryPassingCases
            + DependencyConventionContainerCases().sharedContainerPassingCases
            + DependencyConventionContainerCases().appModelContainerPassingCases
            + DependencyConventionSystemValueCases().systemValuePassingCases
            + DependencyConventionLexicalCases().lexicalPassingCases
    }
}
