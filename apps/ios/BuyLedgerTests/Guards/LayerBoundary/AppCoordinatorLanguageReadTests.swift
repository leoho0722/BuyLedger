//
//  AppCoordinatorLanguageReadTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/30.
//

import Testing

/// `AppCoordinatorLanguageReadScanner` 的守門測試，守住功能 View 不由 AppCoordinator 讀取語言的邊界
///
/// - Note: 禁止的讀法：功能目錄的 View 由 AppCoordinator 讀取語言 (`coordinator.language`)
/// - Note: 允許功能 View 以 `@Environment(\.locale)` 換算 `AppLanguage(locale:)`，
///   依 `.claude/rules/ios-accessibility-localization.md` 的圖表元件條目
/// - Note: 功能自有的 `store.language` 也不在禁止範圍
struct AppCoordinatorLanguageReadTests {

    // MARK: - Properties

    /// 唯一可由根 Coordinator 讀取語言的根畫面，須與掃描命中的檔案精確相等 (`RootNavigationLayout` 以建構參數接收語言)
    private static let rootHostWhitelist: Set<String> = [
        "Features/App/Presentation/Root/RootView.swift",
    ]

    /// 驗證功能目錄掃描到足量檔案，避免守門因掃描路徑失效而空轉通過
    ///
    /// - Throws: 目錄列舉或原始檔讀取失敗時丟出錯誤
    @Test
    func scan_功能目錄_取得足量檔案() throws {
        // Given
        let minimumScannedFileCount = 1
        let scanner = AppCoordinatorLanguageReadScanner(
            sources: try GuardSourceSnapshots.strippedApp.get()
        )

        // When
        let result = scanner.scan()

        // Then
        #expect(result.scannedFileCount >= minimumScannedFileCount, "功能目錄掃描檔數不足")
    }

    // spectra-scenario: app-layer-boundaries / The root-host whitelist is exact
    // spectra-scenario: app-layer-boundaries / Language is a parameter, not a projection
    /// 驗證只有根畫面由 AppCoordinator 讀取語言，命中檔案須與白名單精確相等
    ///
    /// - Throws: 目錄列舉或原始檔讀取失敗時丟出錯誤
    /// - Note: 不把 `AppLanguage(locale:)` 或功能自有的 `store.language` 算作違規，見類型說明
    @Test
    func scan_功能目錄檢視_由AppCoordinator讀取語言僅限根宿主() throws {
        // Given
        let expectedFiles = Self.rootHostWhitelist
        let scanner = AppCoordinatorLanguageReadScanner(
            sources: try GuardSourceSnapshots.strippedApp.get()
        )

        // When
        let result = scanner.scan()
        let hitFiles = Set(result.hits.map(\.file))

        // Then
        #expect(
            hitFiles == expectedFiles,
            "由 AppCoordinator 讀取語言的命中與白名單不符：\(scanner.describe(result.hits))"
        )
    }
}
