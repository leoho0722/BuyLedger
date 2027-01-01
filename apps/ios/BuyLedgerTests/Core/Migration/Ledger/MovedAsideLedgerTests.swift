//
//  MovedAsideLedgerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `MovedAsideLedger` 的單元測試
struct MovedAsideLedgerTests {

    /// 驗證移開共用資料庫時產生的目錄名，讀得回當時的時間
    ///
    /// - Throws: 建立裝置、關閉共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func init_移開時產生的目錄名_讀得回移開的時間() async throws {
        // Given
        let device = try MigrationTestDevice()
        let operations = device.makeAssembly().makeOperations()
        let directoryName = operations.preparer.makeMovedAsideDirectoryName()

        // When
        let ledger = MovedAsideLedger(
            directoryName: directoryName,
            prefix: device.locations.movedAsideDirectoryPrefix
        )

        // Then
        #expect(ledger.movedAt == EpochMilliseconds(MigrationTestValues().launchTime))
        try await operations.ledger.environment.object.close()
        try device.remove()
    }

    /// 驗證目錄名結尾不是時間時沒有時間，不以其他時間代替
    ///
    /// - Parameter suffix: 目錄名在固定開頭之後的部分
    @Test(arguments: ["", "1", "unknown", "2026-12-24", "20261324T093015123Z"])
    func init_目錄名看不出時間_沒有時間(suffix: String) {
        // Given
        let prefix = "BuyLedger-shared-retired-"

        // When
        let ledger = MovedAsideLedger(directoryName: prefix + suffix, prefix: prefix)

        // Then
        #expect(ledger.movedAt == nil)
    }
}
