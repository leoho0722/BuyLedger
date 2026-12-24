//
//  LandingFailureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedMigration
import Testing

@testable import BuyLedger

/// `LandingFailure` 與共用資料庫記錄之間轉換的單元測試
struct LandingFailureTests {

    /// 驗證每一種原因寫進共用資料庫的代碼固定不變，也讀得回來；執行到一半就終止時沒有紀錄
    ///
    /// - Parameters:
    ///   - failure: 沒有完成的原因
    ///   - code: 預期的代碼
    ///   - orderIDs: 預期的訂單編號
    @Test(
        arguments: [
            (.interrupted, nil, []),
            (.notEqual, "notEqual", []),
            (.photosMissing(orderIDs: ["A0005", "A0012"]), "photosMissing", ["A0005", "A0012"]),
            (.failed, "failed", []),
        ] as [(LandingFailure, String?, [String])]
    )
    func sharedStop_每一種原因_代碼固定且讀得回來(
        failure: LandingFailure,
        code: String?,
        orderIDs: [String]
    ) {
        // When
        let stop = failure.sharedStop

        // Then
        #expect(stop?.code == code)
        #expect(stop?.orderIds ?? [] == orderIDs)
        #expect(stop.map { LandingFailure($0) } == code.map { _ in failure })
    }

    /// 驗證不認得的代碼讀不出原因
    @Test
    func init_不認得的代碼_回傳nil() {
        // Given
        let stop = SharedMigration.LandingStop(code: "addedByNewerVersion", orderIds: [])

        // When
        let failure = LandingFailure(stop)

        // Then
        #expect(failure == nil)
    }
}
