//
//  LaunchOwnershipScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation
import Testing

/// 開啟、建立與移開帳本只由啟動準備負責的守門
///
/// Swift 看不到共用模組的 opt-in 標註；使用中的帳本被建立或移開時，會遺失寫入的內容
struct LaunchOwnershipScanTests {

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
