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
            $0.message(saveFailedMessage: "orders.lookup.message.itemRenameFailed")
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
        let paymentMethodEditing = PaymentMethodManagementViewState.Form.makeSample(
            kind: .editing,
            name: "信用卡"
        )
        let resources = [
            LookupAddForm.makeSample().saveFailedMessage,
            LookupManagementViewState.Form.makeSample().saveFailedMessage,
            PaymentMethodManagementViewState.Form.makeSample(kind: .addition).saveFailedMessage,
            LookupManagementViewState.Form.makeSample(originalName: "服飾").saveFailedMessage,
            paymentMethodEditing.saveFailedMessage,
            OrderSourceEditForm.makeSample().saveFailedMessage,
        ]

        // When
        let messages = resources.map { AppLanguage.traditionalChinese.resolve($0) }

        // Then
        #expect(
            messages == [
                "新增失敗，請稍後再試。",
                "新增失敗，請稍後再試。",
                "新增失敗，請稍後再試。",
                "重新命名失敗，請稍後再試。",
                "付款方式編輯失敗，請稍後再試。",
                "訂單來源未能儲存，名稱與設定都維持原樣，請再試一次。",
            ]
        )
    }

    /// 驗證捲動與朗讀用的說明帶著各自的原因，文字和表單上顯示的相同
    @Test("說明帶著各自的原因，文字和表單上顯示的相同")
    func notice_每個原因_帶著原因與顯示的文字() {
        // Given
        let problems: [LookupFormProblem] = [
            .saveFailed,
            .changedElsewhere,
            .removedElsewhere,
            .reloadFailed,
        ]

        // When
        let notices = problems.map {
            $0.notice(
                saveFailedMessage: "orders.lookup.message.itemRenameFailed",
                locale: AppLanguage.traditionalChinese.locale
            )
        }

        // Then
        #expect(
            notices == [
                BLFormProblemNotice(reason: .saveFailed, message: "重新命名失敗，請稍後再試。"),
                BLFormProblemNotice(
                    reason: .changedElsewhere,
                    message: "內容已在別處修改。可以載入最新內容再編輯，或關閉表單。"
                ),
                BLFormProblemNotice(
                    reason: .removedElsewhere,
                    message: "這項內容已在別處刪除，無法儲存。"
                ),
                BLFormProblemNotice(
                    reason: .reloadFailed,
                    message: "無法載入最新內容，請再試一次。"
                ),
            ]
        )
    }

    /// 驗證費用項目表單被業務規則擋下時有說明，沒有存成功的原因優先
    @Test("費用項目表單被規則擋下時有說明")
    func problemNotice_費用項目表單_說明目前的原因() {
        // Given
        let locale = AppLanguage.traditionalChinese.locale
        let forms: [FeeItemEditForm] = [
            .makeSample(rejection: .invalidValue(.rateOutOfRange)),
            .makeSample(rejection: .invalidValue(.rateOutOfRange), problem: .removedElsewhere),
            .makeSample(),
        ]

        // When
        let notices = forms.map { $0.problemNotice(locale: locale) }

        // Then
        #expect(
            notices == [
                BLFormProblemNotice(
                    reason: .inputRejected,
                    message: "比例須介於 0% 至 100% 之間"
                ),
                BLFormProblemNotice(
                    reason: .removedElsewhere,
                    message: "這項內容已在別處刪除，無法儲存。"
                ),
                nil,
            ]
        )
    }

    /// 驗證訂單來源表單被業務規則擋下時有說明，沒有存成功的原因優先
    @Test("訂單來源表單被規則擋下時有說明")
    func problemNotice_訂單來源表單_說明目前的原因() {
        // Given
        let locale = AppLanguage.traditionalChinese.locale
        let forms: [OrderSourceEditForm] = [
            .makeSample(rejection: .nameAlreadyUsed),
            .makeSample(rejection: .nameAlreadyUsed, problem: .removedElsewhere),
            .makeSample(),
        ]

        // When
        let notices = forms.map { $0.problemNotice(locale: locale) }

        // Then
        #expect(
            notices == [
                BLFormProblemNotice(
                    reason: .inputRejected,
                    message: "已有同名的訂單來源"
                ),
                BLFormProblemNotice(
                    reason: .removedElsewhere,
                    message: "這項內容已在別處刪除，無法儲存。"
                ),
                nil,
            ]
        )
    }
}
