//
//  LaunchOwnershipScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation
import Testing

/// 帳本的共用物件只組裝一次，開啟、建立與移開帳本只由啟動準備負責的守門
///
/// Swift 看不到共用模組的 opt-in 標註；使用中的帳本被建立或移開時，會遺失寫入的內容
struct LaunchOwnershipScanTests {

    // MARK: - Properties

    /// 只能在組裝的位置建立或取用的元件，以及每一次呼叫所在的檔案
    private static let restrictedCalls = [
        RestrictedCall(name: "AppLaunchConfigurator", paths: [entryPath]),
        RestrictedCall(name: "startSharedContainer", paths: [entryPath]),
        RestrictedCall(name: "prepareSharedEnvironment", paths: [entryPath]),
        RestrictedCall(name: "makeLaunchPreparer", paths: [entryPath]),
        RestrictedCall(name: "makeCoordinatorDependencies", paths: [entryPath]),
        RestrictedCall(name: "LedgerBackgroundTime", paths: [entryPath]),
        RestrictedCall(name: "initKoin", paths: [assemblyPath]),
        RestrictedCall(name: "appSharedEnvironment", paths: [assemblyPath]),
        RestrictedCall(name: "launchLedger", paths: [assemblyPath]),
        RestrictedCall(name: "LaunchRecordStore", paths: [assemblyPath]),
        RestrictedCall(name: "LegacyStoreFiles", paths: [assemblyPath]),
        RestrictedCall(name: "LedgerLaunchProcedure", paths: [assemblyPath]),
        // 偵錯版在開始之前先寫入 UI 測試的種子，所以有兩種寫法，一次只編譯其中一個
        RestrictedCall(name: "LedgerLaunchPreparer", paths: [assemblyPath, assemblyPath]),
    ]

    /// App 的進入點
    private static let entryPath = "App/BuyLedgerApp.swift"

    /// 啟動的組裝步驟
    private static let assemblyPath = "App/AppLaunchConfigurator.swift"

    // spectra-scenario: order-write-integrity / Database instance is reused
    /// 驗證 App 的正式原始碼只在組裝的位置建立或取用這些元件，次數也相同
    ///
    /// - Parameter restrictedCall: 元件與可以出現的檔案
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test("啟動的元件只在組裝的位置出現", arguments: LaunchOwnershipScanTests.restrictedCalls)
    func findPaths_App原始碼_只在組裝的位置出現(restrictedCall: RestrictedCall) throws {
        // Given
        let sources = try GuardSourceSnapshots.strippedApp.get().strippedSources

        // When
        let paths = try restrictedCall.findPaths(in: sources)

        // Then
        #expect(paths == restrictedCall.paths)
    }

    /// 驗證同一個檔案呼叫兩次會列出兩次，名稱相近、宣告與只提到型別的寫法不算
    ///
    /// - Throws: 規則無法編譯時丟出錯誤
    @Test("同一個檔案呼叫兩次會列出兩次，名稱相近與宣告不算")
    func findPaths_合成原始碼_只列出真正的呼叫() throws {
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
        let paths = try RestrictedCall(name: "Engine", paths: []).findPaths(in: sources)

        // Then
        #expect(paths == ["A.swift", "A.swift", "B.swift", "G.swift", "G.swift"])
    }

    /// 驗證共用模組的帳本入口只在組裝的位置與啟動準備出現
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test("帳本入口只在 App 的組裝處與啟動準備出現")
    func launchLedger_App原始碼_只在允許的位置出現() throws {
        // Given
        let sources = try GuardSourceSnapshots.strippedApp.get().strippedSources

        // When
        let paths = ledgerEntryPaths(in: sources).filter {
            !$0.hasPrefix("App/") && !$0.hasPrefix("Core/Launch/")
        }

        // Then
        #expect(!ledgerEntryPaths(in: sources).isEmpty)
        #expect(paths.isEmpty)
    }

    /// 驗證型別與取得入口的函式都找得到，App 自己同名的型別與名稱相近的不算
    @Test("型別與取得入口的函式都找得到，名稱相近的不算")
    func ledgerEntryPaths_合成原始碼_只列出真正的使用() {
        // Given
        let sources = [
            "A.swift": "let ledger: KotlinReference<any SharedData.LaunchLedger>",
            "B.swift": "environment.object.launchLedger()",
            "C.swift": "environment.object\n    .launchLedger ()",
            "D.swift": "let ledger: LaunchLedger",
            "E.swift": "let result: any SharedData.LaunchLedgerResult",
            "F.swift": "launch.launchLedgers()",
        ]

        // When
        let paths = ledgerEntryPaths(in: sources)

        // Then
        #expect(paths == ["A.swift", "B.swift", "C.swift"])
    }
}

// MARK: - Private Method

private extension LaunchOwnershipScanTests {

    /// 使用共用模組帳本入口的檔案
    ///
    /// - Parameter sources: 以相對路徑為鍵的原始碼
    /// - Returns: 依路徑排序的檔案
    func ledgerEntryPaths(in sources: [String: String]) -> [String] {
        sources
            .filter { _, source in
                source.contains(
                    #/SharedData\s*\.\s*LaunchLedger(?![A-Za-z0-9_])|\.\s*launchLedger\s*\(/#
                )
            }
            .keys
            .sorted()
    }
}
