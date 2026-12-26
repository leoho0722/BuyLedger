//
//  SharedLedgerErrorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import Testing

@testable import BuyLedger

/// `SharedLedgerError` 的單元測試
struct SharedLedgerErrorTests {

    /// 驗證等待途中被取消時結果算不明，不當成確定沒有寫入
    @Test
    func mapWrite_呼叫被取消_結果不明() async {
        // When
        let error = await #expect(throws: SharedLedgerError.self) {
            try await SharedLedgerError.mapWrite { throw CancellationError() }
        }

        // Then
        #expect(error == .interrupted)
        #expect(error?.isOutcomeUnknown == true)
        #expect(error?.resultCode == "interrupted")
    }

    /// 驗證寫入之後才整理不出內容時算不明，寫入失敗時確定沒有寫入
    @Test
    func init_寫入回報的失敗_分辨有沒有寫入() {
        // When
        let errors = [SharedData.LedgerFailureKind.FETCH_FAILED, .SAVE_FAILED].map { kind in
            SharedLedgerError(
                writing: SharedData.LedgerFailure(
                    kind: kind,
                    entity: "",
                    reference: "",
                    field: "",
                    diagnosticCode: "代碼"
                )
            )
        }

        // Then
        #expect(
            errors == [
                .committedWithUnreadableResult(diagnosticCode: "代碼"),
                .failed(diagnosticCode: "代碼"),
            ]
        )
        #expect(errors.map(\.isOutcomeUnknown) == [true, false])
        #expect(errors.map(\.resultCode) == ["代碼", "代碼"])
    }
}
