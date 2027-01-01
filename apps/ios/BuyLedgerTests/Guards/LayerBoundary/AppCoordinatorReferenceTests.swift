//
//  AppCoordinatorReferenceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

/// `AppCoordinatorReferenceScanner` 的守門測試，守住只有根畫面與組裝根認得 `AppCoordinator`
struct AppCoordinatorReferenceTests {

    @Test("型別宣告、建構、環境讀取與字串內插都算引用", arguments: [
        "@Environment(AppCoordinator.self) private var coordinator",
        "private let dependencies: AppCoordinator.Dependencies?",
        "extension AppCoordinator {}",
        #"let name = "\(AppCoordinator.self)""#,
    ])
    func referenceLines_引用型別名_回報行號(source: String) {
        // Given
        let scanner = AppCoordinatorReferenceScanner(sources: SwiftSourceSnapshot())

        // When
        let lines = scanner.referenceLines(in: source)

        // Then
        #expect(lines == [1])
    }

    @Test("註解、字串與名稱相近的識別字不算引用", arguments: [
        "/// 把前往其他畫面的要求交給 `AppCoordinator`",
        "// AppCoordinator",
        "/*\n AppCoordinator\n */",
        #"let name = "AppCoordinator""#,
        "let tests: AppCoordinatorTests",
        "@Environment(DashboardCoordinator.self) private var coordinator",
    ])
    func referenceLines_不是型別引用_沒有命中(source: String) {
        // Given
        let scanner = AppCoordinatorReferenceScanner(sources: SwiftSourceSnapshot())

        // When
        let lines = scanner.referenceLines(in: source)

        // Then
        #expect(lines.isEmpty)
    }

    // spectra-scenario: app-layer-boundaries / A feature view no longer names the root store
    @Test("只有根畫面與組裝根引用 AppCoordinator")
    func scan_正式原始碼_引用檔案與允許清單完全一致() throws {
        // Given
        // 可以引用 `AppCoordinator` 的檔案與各自的理由，須與掃描命中的檔案完全一致
        let allowedFiles: [String: String] = [
            "App/AppCoordinator.swift": "宣告型別本身",
            "App/AppLaunchConfigurator.swift": "組裝根建立交給每個視窗的相依物件",
            "App/BuyLedgerApp.swift": "App 進入點持有相依物件並交給根畫面",
            "Features/App/Presentation/Root/RootWindowView.swift": "視窗的最外層建立並持有每個視窗的 Coordinator",
            "Features/App/Presentation/Root/RootView.swift": "根畫面依 Coordinator 的狀態切換內容並放進環境",
            "Features/App/Presentation/Root/RootNavigationLayout.swift":
                "根導覽版面讀取選取的分頁與各分頁的 Coordinator",
            "Features/App/Presentation/Root/LateFailureNoticeModifier.swift":
                "畫面關閉後寫入失敗的通知讀取顯示條件",
        ]
        let expectedFiles = Set(allowedFiles.keys)
        let scanner = AppCoordinatorReferenceScanner(
            sources: try GuardSourceSnapshots.strippedApp.get()
        )

        // When
        let result = scanner.scan()
        let hitFiles = Set(result.hits.map(\.file))

        // Then
        let hitDescription = result.hits
            .map { "\($0.file):\($0.line)" }
            .joined(separator: "、")
        #expect(result.scannedFileCount > expectedFiles.count, "正式原始碼掃描檔數不足")
        #expect(hitFiles == expectedFiles, "AppCoordinator 的引用與允許清單不符：\(hitDescription)")
    }
}
