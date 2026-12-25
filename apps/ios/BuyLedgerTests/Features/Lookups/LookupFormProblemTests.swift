//
//  LookupFormProblemTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `LookupFormProblem` 的單元測試，涵蓋共用原因的對映、能不能載入最新內容與說明文字
@MainActor
struct LookupFormProblemTests {

    /// 驗證共用模組的四個原因各對映成一個原因，只有內容過期時可以載入最新內容
    @Test("四個原因逐一對映，只有內容過期時可以載入最新內容")
    func init_共用模組的每個原因_對映並決定能否載入() {
        // Given
        let problems: [SharedPresentation.lookups.LookupFormProblem] = [
            .SAVE_FAILED,
            .CHANGED_ELSEWHERE,
            .REMOVED_ELSEWHERE,
            .RELOAD_FAILED,
        ]

        // When
        let mapped = problems.map { LookupFormProblem($0) }

        // Then
        #expect(mapped == [.saveFailed, .changedElsewhere, .removedElsewhere, .reloadFailed])
        #expect(mapped.map(\.canLoadLatest) == [false, true, false, true])
    }

    /// 驗證寫入失敗使用表單自己的文字，其他原因使用共同的文字；表單顯示與 VoiceOver 朗讀的都是它
    @Test("寫入失敗使用表單自己的文字，其他原因使用共同的文字")
    func message_每個原因_顯示對應文字() {
        // Given
        let problems: [LookupFormProblem] = [
            .saveFailed,
            .changedElsewhere,
            .removedElsewhere,
            .reloadFailed,
        ]

        // When
        let messages = problems.map {
            $0.message(saveFailedMessage: "orders.lookup.message.itemRenamedTry")
        }

        // Then
        #expect(
            messages.map { AppLanguage.traditionalChinese.resolve($0) } == [
                "重新命名失敗，請稍後再試。",
                "內容已在別處修改。可以載入最新內容再編輯，或關閉表單。",
                "這項內容已在別處刪除，無法儲存。",
                "無法載入最新內容，請再試一次。",
            ]
        )
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    /// 驗證新增、改名、付款方式編輯與訂單來源編輯寫入失敗時，各自說明是哪個操作失敗
    @Test("各種表單寫入失敗時說明是哪個操作失敗")
    func saveFailedMessage_各種表單_說明失敗的操作() {
        // Given
        let resources = [
            LookupAddForm.makeSample().saveFailedMessage,
            LookupRenameForm.makeSample(originalName: "服飾").saveFailedMessage,
            PaymentMethodEditForm.makeSample(name: "信用卡").saveFailedMessage,
            OrderSourceEditForm.makeSample().saveFailedMessage,
        ]

        // When
        let messages = resources.map { AppLanguage.traditionalChinese.resolve($0) }

        // Then
        #expect(
            messages == [
                "新增失敗，請稍後再試。",
                "重新命名失敗，請稍後再試。",
                "付款方式編輯失敗，請稍後再試。",
                "訂單來源未能儲存，名稱與設定都維持原樣，請再試一次。",
            ]
        )
    }
}
