//
//  MigrationOwnershipScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

/// 資料遷移的元件只建立一次的守門
///
/// 第二個引擎不會和第一個排隊，第二份狀態檔的副本會蓋掉第一份寫入的內容
struct MigrationOwnershipScanTests {

    // MARK: - Properties

    /// 只能建立或取用一次的元件，以及唯一可以出現的檔案
    private static let owners = [
        Owner(expression: "MigrationAssembly", path: "App/AppLaunchConfigurator.swift"),
        Owner(expression: "appSharedEnvironment", path: "App/AppLaunchConfigurator.swift"),
        Owner(expression: "MigrationEngine", path: "App/Migration/MigrationAssembly.swift"),
        Owner(expression: "MigrationStateStore", path: "App/Migration/MigrationAssembly.swift"),
        Owner(
            expression: "LedgerWriteCoordinator",
            path: "App/Migration/MigrationAssembly.swift"
        ),
        Owner(expression: "makeRuntime", path: "App/AppLaunchConfigurator.swift"),
        Owner(expression: "prepareMigrationService", path: "App/BuyLedgerApp.swift"),
        Owner(expression: "makeOperations", path: "App/Migration/MigrationAssembly.swift"),
        Owner(expression: "OrderMirror", path: "Features/Orders/Data/OrderService.swift"),
        Owner(expression: "CampaignMirror", path: "Features/Campaigns/Data/CampaignService.swift"),
        Owner(expression: "LookupMirror", path: "Features/Lookups/Data/LookupService.swift"),
    ]

    /// 驗證 App 的正式原始碼只在組裝的位置建立一次遷移的元件
    ///
    /// - Parameter owner: 元件與唯一可以出現的檔案
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test(arguments: MigrationOwnershipScanTests.owners)
    func callPaths_App原始碼_只在組裝的位置出現一次(owner: Owner) throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let paths = try callPaths(of: owner.expression, in: sources)

        // Then
        #expect(paths == [owner.path])
    }

    /// 驗證只有 Service 自己與它的鏡像建立只寫 SwiftData 的版本，其他地方的寫入都會在共用資料庫重做
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func swiftDataServices_App原始碼_只在Service與鏡像建立() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let paths = sources.filter { $0.value.contains(/\.swiftData\s*\(/) }.keys.sorted()

        // Then
        #expect(
            paths == [
                "Features/Campaigns/Data/CampaignMirror.swift",
                "Features/Campaigns/Data/CampaignService.swift",
                "Features/Lookups/Data/LookupMirror.swift",
                "Features/Lookups/Data/LookupService.swift",
                "Features/Orders/Data/OrderMirror.swift",
                "Features/Orders/Data/OrderService.swift",
            ]
        )
    }

    /// 驗證資料遷移只在對齊時改寫 SwiftData，其他步驟都只讀取
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func databaseWrites_遷移原始碼_只在對齊改寫SwiftData() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger/Core/Migration")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let paths = sources.filter { $0.value.contains(/\bdatabase\s*\.write\b/) }.keys.sorted()

        // Then
        #expect(paths == ["Alignment/ReverseAlignment.swift"])
    }

    /// 驗證同一個檔案呼叫兩次會列出兩次，名稱相近、宣告與只提到型別的寫法不算
    ///
    /// - Throws: 規則無法編譯時丟出錯誤
    @Test
    func callPaths_合成原始碼_只列出真正的呼叫() throws {
        // Given
        let sources = [
            "A.swift": "let first = Engine(mode: .a)\nlet second = Engine (mode: .b)",
            "B.swift": "let engine = Engine.init(mode: .a)",
            "C.swift": "let engine = LegacyEngine(mode: .a)",
            "D.swift": "final class Engine: Sendable {}\nlet engine: Engine",
            "E.swift": "let probe = EngineProbe(mode: .a)",
            "F.swift": "func Engine(mode: Mode) {}\nprivate func  Engine() {}",
        ]

        // When
        let paths = try callPaths(of: "Engine", in: sources)

        // Then
        #expect(paths == ["A.swift", "A.swift", "B.swift"])
    }
}

// MARK: - Nested Types

extension MigrationOwnershipScanTests {

    /// 只能建立或取用一次的元件
    struct Owner: Sendable {

        /// 型別或函式的名稱
        let expression: String

        /// 唯一可以出現的檔案
        let path: String
    }
}

// MARK: - Private Method

private extension MigrationOwnershipScanTests {

    /// 呼叫指定型別的建構式或函式的檔案；找不到只寫 `.init(` 而型別標註在別處的建構
    ///
    /// - Parameters:
    ///   - name: 型別或函式的名稱
    ///   - sources: 以相對路徑為鍵的原始碼
    /// - Returns: 依路徑排序的檔案，每次呼叫列出一次
    /// - Throws: 規則無法編譯時丟出錯誤
    func callPaths(of name: String, in sources: [String: String]) throws -> [String] {
        let call = try Regex(
            "(?:^|[^A-Za-z0-9_])(func\\s+)?\(name)(?:\\.init)?\\s*\\(",
            as: (Substring, Substring?).self
        )
        return sources
            .flatMap { path, source in
                source.matches(of: call)
                    .filter { $0.output.1 == nil }
                    .map { _ in path }
            }
            .sorted()
    }
}
