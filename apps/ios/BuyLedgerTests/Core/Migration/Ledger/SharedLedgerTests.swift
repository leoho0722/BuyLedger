//
//  SharedLedgerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Testing

@testable import BuyLedger

/// `SharedLedger` 的整合測試，使用真的共用資料庫
struct SharedLedgerTests {

    // spectra-scenario: primary-store-switch / The integrity check does not complete
    /// 驗證檢查做不完時不會當成毀損，開啟之後再檢查就知道帳本完好
    ///
    /// - Throws: 建立或刪除暫存目錄、操作共用資料庫失敗時丟出錯誤
    @Test("檢查做不完時不當成毀損")
    func checkIntegrity_資料庫還沒開啟_回報沒有檢查完() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(SharedLedgerTestSupport().makeEnvironment(in: directory))
        let ledger = SharedLedger(environment: environment)

        // When
        let beforeOpening = await ledger.checkIntegrity()
        _ = try await environment.object.makeLegacyImportSession().begin()
        let afterOpening = await ledger.checkIntegrity()

        // Then
        #expect(beforeOpening == .notCompleted)
        #expect(afterOpening == .intact)
        try await environment.object.close()
        try directory.remove()
    }
}
