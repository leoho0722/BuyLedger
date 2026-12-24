//
//  SharedLedgerRecordWriteTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedMigration
import Testing

@testable import BuyLedger

/// `SharedLedger` 記錄重做的寫入的單元測試
struct SharedLedgerRecordWriteTests {

    /// 驗證每一次重做都計入次數，只有不同與不明的結果留下問題，內容只有操作、代碼與欄位名稱
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func recordWrite_三種結果_計入次數並只記下不同與不明() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = SharedLedger(environment: environment)
            let difference = ReturnedContentDifference(
                primaryCode: "succeeded",
                secondaryCode: "succeeded",
                fieldNames: ["profit", "notes"]
            )

            // When
            await ledger.recordWrite("saveOrder", .same)
            await ledger.recordWrite("mergeOrders", .different(difference))
            await ledger.recordWrite("removeOrder", .unknown)

            // Then
            let status = try await environment.object.migrationLedger().status()
            let issues = try #require(await ledger.status()?.issues)
            #expect(status?.shadow.writeCount == 3)
            #expect(issues.count == 2)
            #expect(
                issues.contains(
                    MigrationIssue(
                        code: "shadowResultMismatch",
                        entity: "",
                        reference: "",
                        detail: "mergeOrders source=succeeded shared=succeeded fields=profit,notes"
                    )
                )
            )
            #expect(
                issues.contains(
                    MigrationIssue(
                        code: "shadowResultUnknown",
                        entity: "",
                        reference: "",
                        detail: "removeOrder"
                    )
                )
            )
        }
    }
}
