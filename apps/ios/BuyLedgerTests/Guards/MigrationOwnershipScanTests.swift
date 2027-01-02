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
    private static let restrictedCalls = [
        // 正式的啟動不再開啟 SwiftData，也不組裝遷移的元件
        RestrictedCall(name: "makeBootstrap", paths: []),
        RestrictedCall(name: "LegacyStore", paths: []),
        RestrictedCall(name: "MigrationAssembly", paths: []),
        RestrictedCall(name: "makeRuntime", paths: []),
        RestrictedCall(name: "MigrationEngine", paths: [assemblyPath]),
        RestrictedCall(name: "MigrationStateStore", paths: [assemblyPath]),
        RestrictedCall(name: "makeOperations", paths: [assemblyPath]),
        RestrictedCall(name: "LedgerComparison", paths: [assemblyPath]),
        RestrictedCall(name: "SwitchProcedure", paths: [assemblyPath]),
        // 畫面不直接取用 SwiftData 的容器
        RestrictedCall(name: "modelContainer", paths: []),
        // 只用在切換之前的比對；畫面只讀共用資料庫
        RestrictedCall(name: "OrderReadComparison", paths: [assemblyPath]),
        RestrictedCall(name: "CampaignReadComparison", paths: [assemblyPath]),
        RestrictedCall(name: "LookupReadComparison", paths: [assemblyPath]),
    ]

    /// 組裝遷移元件的檔案
    private static let assemblyPath = "App/Migration/MigrationAssembly.swift"

    /// 驗證 App 的正式原始碼只在組裝的位置開啟資料庫與建立遷移的元件，次數也相同
    ///
    /// - Parameter restrictedCall: 元件與可以出現的檔案
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test(arguments: MigrationOwnershipScanTests.restrictedCalls)
    func callPaths_App原始碼_只在組裝的位置出現(restrictedCall: RestrictedCall) throws {
        // Given
        let sources = try GuardSourceSnapshots.strippedApp.get().strippedSources

        // When
        let paths = try restrictedCall.findPaths(in: sources)

        // Then
        #expect(paths == restrictedCall.paths)
    }

    // spectra-scenario: primary-store-switch / Looking for a switch in the interface
    /// 驗證只有啟動時的準備會改用共用資料庫，任何畫面都不改變以哪一個資料庫為主
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func recordSwitch_App原始碼_只在啟動時呼叫() throws {
        // Given
        let sources = try GuardSourceSnapshots.strippedApp.get().strippedSources

        // When
        let paths = Set(try RestrictedCall(name: "recordSwitch", paths: []).findPaths(in: sources))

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
        let sources = try GuardSourceSnapshots.strippedApp.get().strippedSources

        // When
        let paths = try ["LegacyCampaignReader", "LegacyLookupReader", "LegacyOrderReader"]
            .flatMap { try RestrictedCall(name: $0, paths: []).findPaths(in: sources) }

        // Then
        #expect(
            paths == [
                "Features/Campaigns/Data/CampaignReadComparison.swift",
                "Features/Lookups/Data/LookupReadComparison.swift",
                "Features/Orders/Data/OrderReadComparison.swift",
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
        let sources = try GuardSourceSnapshots.strippedApp.get().strippedSources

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
}
