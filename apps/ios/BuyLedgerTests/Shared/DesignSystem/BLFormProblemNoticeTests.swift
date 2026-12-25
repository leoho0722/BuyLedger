//
//  BLFormProblemNoticeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `BLFormProblemNotice` 的單元測試，涵蓋朗讀的時機與顯示的列
struct BLFormProblemNoticeTests {

    /// 驗證第一次出現、換成另一個原因與再次失敗都朗讀，重新載入期間換回已知的原因不朗讀
    ///
    /// - Parameters:
    ///   - previous: 原本說明的原因
    ///   - current: 換成的原因
    ///   - expected: 是否朗讀
    @Test(
        "只有重新載入期間換回「已在別處修改」時不朗讀",
        arguments: [
            (nil, .inputRejected, true),
            (nil, .saveFailed, true),
            (nil, .changedElsewhere, true),
            (.inputRejected, .saveFailed, true),
            (.changedElsewhere, .reloadFailed, true),
            (.changedElsewhere, .removedElsewhere, true),
            (.reloadFailed, .removedElsewhere, true),
            (.reloadFailed, .changedElsewhere, false),
        ] as [(BLFormProblemNotice.Reason?, BLFormProblemNotice.Reason, Bool)]
    )
    func needsAnnouncement_換成另一個原因_只在使用者已經知道時不朗讀(
        previous: BLFormProblemNotice.Reason?,
        current: BLFormProblemNotice.Reason,
        expected: Bool
    ) {
        // Given
        let notice = BLFormProblemNotice(reason: current, message: "current")

        // When
        let actual = notice.needsAnnouncement(
            replacing: previous.map { BLFormProblemNotice(reason: $0, message: "previous") }
        )

        // Then
        #expect(actual == expected)
    }

    /// 驗證不符合規則的說明和沒有存成功的說明在不同的列
    ///
    /// - Parameters:
    ///   - reason: 原因
    ///   - expected: 顯示的列
    @Test(
        "不符合規則和沒有存成功的說明在不同的列",
        arguments: [
            (.inputRejected, .rejection),
            (.saveFailed, .problem),
            (.changedElsewhere, .problem),
            (.removedElsewhere, .problem),
            (.reloadFailed, .problem),
        ] as [(BLFormProblemNotice.Reason, BLFormProblemNotice.Row)]
    )
    func row_每個原因_對應到顯示的列(
        reason: BLFormProblemNotice.Reason,
        expected: BLFormProblemNotice.Row
    ) {
        // Given
        let notice = BLFormProblemNotice(reason: reason, message: "message")

        // When
        let row = notice.row

        // Then
        #expect(row == expected)
    }
}
