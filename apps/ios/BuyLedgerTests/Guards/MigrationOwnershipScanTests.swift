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

    /// 只能在組裝的位置建立或取用的元件，以及可以出現的檔案；每個檔案只能出現一次
    private static let owners = [
        Owner(expression: "makeBootstrap", paths: ["App/AppLaunchConfigurator.swift"]),
        Owner(expression: "preparePersistence", paths: ["App/BuyLedgerApp.swift"]),
        Owner(expression: "MigrationAssembly", paths: ["App/AppLaunchConfigurator.swift"]),
        Owner(expression: "appSharedEnvironment", paths: ["App/AppLaunchConfigurator.swift"]),
        Owner(expression: "makeRuntime", paths: ["App/AppLaunchConfigurator.swift"]),
        Owner(expression: "prepareMigrationService", paths: ["App/BuyLedgerApp.swift"]),
        Owner(expression: "MigrationBackgroundTime", paths: ["App/BuyLedgerApp.swift"]),
        Owner(expression: "MigrationEngine", paths: [assemblyPath]),
        Owner(expression: "MigrationStateStore", paths: [assemblyPath]),
        Owner(expression: "LedgerWriteCoordinator", paths: [assemblyPath]),
        Owner(expression: "LedgerWriteBack", paths: [assemblyPath]),
        Owner(expression: "LedgerWriteBackHook", paths: [assemblyPath]),
        // 一次接上掛勾，一次交給協調者；畫面取得寫入器就能繞過排他區段的檢查
        Owner(expression: "ledgerWriter", paths: [assemblyPath, assemblyPath]),
        Owner(expression: "makeOperations", paths: [assemblyPath]),
        Owner(expression: "LedgerComparison", paths: [assemblyPath]),
        Owner(expression: "SwitchProcedure", paths: [assemblyPath]),
        Owner(expression: "AlignmentProcedure", paths: [assemblyPath]),
        // 畫面不直接取用 SwiftData 的容器
        Owner(expression: "modelContainer", paths: []),
        // 比對用的鏡像只取它的讀取探針
        Owner(
            expression: "OrderMirror",
            paths: [assemblyPath, "Features/Orders/Data/OrderService.swift"]
        ),
        Owner(
            expression: "CampaignMirror",
            paths: [assemblyPath, "Features/Campaigns/Data/CampaignService.swift"]
        ),
        Owner(
            expression: "LookupMirror",
            paths: [assemblyPath, "Features/Lookups/Data/LookupService.swift"]
        ),
    ]

    /// 組裝遷移元件的檔案
    private static let assemblyPath = "App/Migration/MigrationAssembly.swift"

    // spectra-scenario: persistence-failure-recovery / The app opens the store once
    // spectra-scenario: persistence-failure-recovery / Services do not construct or share their own production container
    // spectra-scenario: persistence-failure-recovery / The app scene does not attach the production container
    /// 驗證 App 的正式原始碼只在組裝的位置開啟資料庫與建立遷移的元件，每個位置一次
    ///
    /// - Parameter owner: 元件與可以出現的檔案
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test(arguments: MigrationOwnershipScanTests.owners)
    func callPaths_App原始碼_只在組裝的位置出現一次(owner: Owner) throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let paths = try callPaths(of: owner.expression, in: sources)

        // Then
        #expect(paths == owner.paths)
    }

    // spectra-scenario: primary-store-switch / Looking for a switch in the interface
    /// 驗證要以哪一個資料庫為主只在啟動時決定，任何畫面都不讀取也不改變它
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func primaryStore_App原始碼_只在啟動時決定() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let readers = sources.filter { readsPrimaryStore($0.value) }.keys.sorted()
        let writers = sources.filter { changesPrimaryStore($0.value) }.keys.sorted()

        // Then
        #expect(readers == ["App/AppLaunchConfigurator.swift"])
        #expect(writers == ["Core/Migration/Engine/MigrationOperations.swift"])
    }

    /// 驗證只有 Service 自己、它的鏡像與寫回建立只寫 SwiftData 的版本，畫面的寫入一定會到兩個資料庫
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func swiftDataServices_App原始碼_只在Service與鏡像和寫回建立() throws {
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
                "Features/Campaigns/Data/CampaignWriteBack.swift",
                "Features/Lookups/Data/LookupMirror.swift",
                "Features/Lookups/Data/LookupService.swift",
                "Features/Lookups/Data/LookupWriteBack.swift",
                "Features/Orders/Data/OrderMirror.swift",
                "Features/Orders/Data/OrderService.swift",
                "Features/Orders/Data/OrderWriteBack.swift",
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
        let paths = sources.filter { writesDatabase($0.value) }.keys.sorted()

        // Then
        #expect(paths == ["Alignment/ReverseAlignment.swift"])
    }

    /// 驗證前面接著其他物件的寫法也找得到，名稱相近的不算
    @Test
    func rules_合成原始碼_不受前綴影響() {
        // Given
        let reads = ["PrimaryLedgerStore.current", "BuyLedger.PrimaryLedgerStore\n    .current"]
        let changes = ["coordinator.use(store)", "await preparer.coordinator.use (store)"]
        let writes = ["database.write { }", "try await preparer.database\n    .write { }"]

        // When
        let unrelatedMatches = [
            readsPrimaryStore("MigrationPrimaryLedgerStore.current"),
            changesPrimaryStore("coordinator.useCache(store)"),
            writesDatabase("sharedDatabase.write { }"),
            writesDatabase("database.writeCount"),
        ]

        // Then
        #expect(reads.map(readsPrimaryStore) == [true, true])
        #expect(changes.map(changesPrimaryStore) == [true, true])
        #expect(writes.map(writesDatabase) == [true, true])
        #expect(unrelatedMatches == [false, false, false, false])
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

    /// 是否讀取這個版本要以哪一個資料庫為主
    ///
    /// - Parameter source: 去掉註解與字串的原始碼
    /// - Returns: 有讀取時為 `true`
    func readsPrimaryStore(_ source: String) -> Bool {
        source.contains(/(?:^|[^A-Za-z0-9_])PrimaryLedgerStore\s*\./)
    }

    /// 是否改變寫入的方向
    ///
    /// - Parameter source: 去掉註解與字串的原始碼
    /// - Returns: 有改變時為 `true`
    func changesPrimaryStore(_ source: String) -> Bool {
        source.contains(/\.\s*use\s*\(/)
    }

    /// 是否直接寫入 SwiftData 的資料庫
    ///
    /// - Parameter source: 去掉註解與字串的原始碼
    /// - Returns: 有寫入時為 `true`
    func writesDatabase(_ source: String) -> Bool {
        source.contains(/(?:^|[^A-Za-z0-9_])database\s*\.\s*write(?![A-Za-z0-9_])/)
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
            .flatMap { path, source in
                source.matches(of: call)
                    .filter { $0.output.1 == nil }
                    .map { _ in path }
            }
            .sorted()
    }
}
