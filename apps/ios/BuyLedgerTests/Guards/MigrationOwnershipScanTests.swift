//
//  MigrationOwnershipScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

/// SwiftData 資料庫與資料遷移的元件只建立一次的守門
///
/// 第二個容器會讓同一份資料有兩個狀態，第二個引擎不會和第一個排隊，第二份狀態檔的副本會蓋掉第一份寫入的內容
struct MigrationOwnershipScanTests {

    // MARK: - Properties

    /// 只能在組裝的位置建立或取用的元件，以及每一次呼叫所在的檔案
    private static let owners = [
        Owner(expression: "makePlatform", paths: ["App/BuyLedgerApp.swift"]),
        Owner(expression: "makeBootstrap", paths: ["App/AppLaunchConfigurator.swift"]),
        Owner(expression: "prepareLegacyStore", paths: ["App/BuyLedgerApp.swift"]),
        Owner(expression: "makeLegacyStore", paths: ["App/AppLaunchConfigurator.swift"]),
        // Preview 與正式的資料庫各一次，UI 測試的兩種啟動各一次
        Owner(
            expression: "LegacyStore",
            paths: [
                "App/AppLaunchConfigurator.swift",
                "App/AppLaunchConfigurator.swift",
                "App/Testing/BLUITestHarness.swift",
                "App/Testing/BLUITestHarness.swift",
            ]
        ),
        Owner(expression: "MigrationAssembly", paths: ["App/AppLaunchConfigurator.swift"]),
        Owner(expression: "appSharedEnvironment", paths: ["App/AppLaunchConfigurator.swift"]),
        Owner(expression: "makeRuntime", paths: ["App/AppLaunchConfigurator.swift"]),
        Owner(expression: "prepareMigrationService", paths: ["App/BuyLedgerApp.swift"]),
        Owner(expression: "LedgerBackgroundTime", paths: ["App/BuyLedgerApp.swift"]),
        Owner(expression: "makeCoordinatorDependencies", paths: ["App/BuyLedgerApp.swift"]),
        Owner(expression: "MigrationEngine", paths: [assemblyPath]),
        Owner(expression: "MigrationStateStore", paths: [assemblyPath]),
        Owner(expression: "makeOperations", paths: [assemblyPath]),
        Owner(expression: "LedgerComparison", paths: [assemblyPath]),
        Owner(expression: "SwitchProcedure", paths: [assemblyPath]),
        // 畫面不直接取用 SwiftData 的容器
        Owner(expression: "modelContainer", paths: []),
        // 只用在切換之前的比對；畫面只讀共用資料庫
        Owner(expression: "OrderMirror", paths: [assemblyPath]),
        Owner(expression: "CampaignMirror", paths: [assemblyPath]),
        Owner(expression: "LookupMirror", paths: [assemblyPath]),
    ]

    /// 組裝遷移元件的檔案
    private static let assemblyPath = "App/Migration/MigrationAssembly.swift"

    // spectra-scenario: order-write-integrity / Database instance is reused
    /// 驗證 App 的正式原始碼只在組裝的位置開啟資料庫與建立遷移的元件，次數也相同
    ///
    /// - Parameter owner: 元件與可以出現的檔案
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test(arguments: MigrationOwnershipScanTests.owners)
    func callPaths_App原始碼_只在組裝的位置出現(owner: Owner) throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let paths = try callPaths(of: owner.expression, in: sources)

        // Then
        #expect(paths == owner.paths)
    }

    // spectra-scenario: primary-store-switch / Looking for a switch in the interface
    /// 驗證只有啟動時的準備會改用共用資料庫，任何畫面都不改變以哪一個資料庫為主
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func recordSwitch_App原始碼_只在啟動時呼叫() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let paths = Set(try callPaths(of: "recordSwitch", in: sources))

        // Then
        #expect(
            paths == [
                "Core/Migration/Launch/LaunchPreparation+Resolution.swift",
                "Core/Migration/Launch/PrimarySwitchRecorder.swift",
                "Core/Migration/Launch/SwitchProcedure.swift",
                "Core/Migration/Ledger/SharedLedger.swift",
            ]
        )
    }

    /// 驗證只有切換前的比對讀取 SwiftData 的訂單、開團與主檔，畫面的內容一定來自共用資料庫
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func legacyReaders_App原始碼_只在比對使用() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let paths = try ["LegacyCampaignReader", "LegacyLookupReader", "LegacyOrderReader"]
            .flatMap { try callPaths(of: $0, in: sources) }

        // Then
        #expect(
            paths == [
                "Features/Campaigns/Data/CampaignMirror.swift",
                "Features/Lookups/Data/LookupMirror.swift",
                "Features/Orders/Data/OrderMirror.swift",
            ]
        )
    }

    /// 驗證 App 只在 Preview 使用的幣別快取寫入 SwiftData，訂單、開團與主檔都不寫回；
    /// 延後開啟資料庫的 `LegacyStore` 只轉交呼叫，自己不寫入
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func databaseWrites_App原始碼_不寫回訂單開團與主檔() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let paths = sources.filter { writesDatabase($0.value) }.keys.sorted()

        // Then
        #expect(
            paths == [
                "Core/Currency/SwiftDataCurrencyCache.swift",
                "Core/Migration/Import/LegacyStore.swift",
            ]
        )
    }

    /// 驗證前面接著其他物件的寫法也找得到，名稱相近的不算
    @Test
    func writesDatabase_合成原始碼_不受前綴影響() {
        // Given
        let writes = [
            "database.write { }",
            "try await preparer.database\n    .write { }",
            "try await reporter.legacyStore.write { }",
            "try await openedDatabase.write(body)",
        ]

        // When
        let unrelatedMatches = [
            writesDatabase("sharedDatabase.write { }"),
            writesDatabase("database.writeCount"),
        ]

        // Then
        #expect(writes.map(writesDatabase) == [true, true, true, true])
        #expect(unrelatedMatches == [false, false])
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
            "G.swift": "let engine = Engine { request in }\nlet other = Engine{ request in }",
            "H.swift": "extension Engine {}\nstruct Engine {}\nfunc make() -> Engine {}",
        ]

        // When
        let paths = try callPaths(of: "Engine", in: sources)

        // Then
        #expect(paths == ["A.swift", "A.swift", "B.swift", "G.swift", "G.swift"])
    }
}

// MARK: - Nested Types

extension MigrationOwnershipScanTests {

    /// 只能在組裝的位置建立或取用的元件
    struct Owner: Sendable {

        /// 型別或函式的名稱
        let expression: String

        /// 可以出現的檔案，依路徑排序
        let paths: [String]
    }
}

// MARK: - Private Method

private extension MigrationOwnershipScanTests {

    /// 是否直接寫入 SwiftData 的資料庫
    ///
    /// - Parameter source: 去掉註解與字串的原始碼
    /// - Returns: 有寫入時為 `true`
    func writesDatabase(_ source: String) -> Bool {
        source.contains(
            #/
            (?:^|[^A-Za-z0-9_])
            (?:database|openedDatabase|legacyStore)\s*\.\s*write
            (?![A-Za-z0-9_])
            /#
        )
    }

    /// 呼叫指定型別的建構式或函式的檔案；找不到只寫 `.init(` 而型別標註在別處的建構
    ///
    /// - Parameters:
    ///   - name: 型別或函式的名稱
    ///   - sources: 以相對路徑為鍵的原始碼
    /// - Returns: 依路徑排序的檔案，每次呼叫列出一次
    /// - Throws: 規則無法編譯時丟出錯誤
    func callPaths(of name: String, in sources: [String: String]) throws -> [String] {
        // 參數只有一個 closure 時沒有小括號；宣告與回傳型別後面也接大括號，所以要排除
        let declaration = "(?:func|extension|class|struct|enum|actor)\\s+|->\\s*"
        let call = try Regex(
            "(?:^|[^A-Za-z0-9_])(\(declaration))?\(name)(?:\\.init)?\\s*[({]",
            as: (Substring, Substring?).self
        )
        return sources
            // 先以名稱篩選，不含名稱的檔案不可能有呼叫
            .filter { $0.value.contains(name) }
            .flatMap { path, source in
                source.matches(of: call)
                    .filter { $0.output.1 == nil }
                    .map { _ in path }
            }
            .sorted()
    }
}
