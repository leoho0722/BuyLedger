//
//  PaymentMethodManagementViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `PaymentMethodManagementViewState` 的單元測試，涵蓋共用狀態的對映、分類、呈現規則與焦點規則
struct PaymentMethodManagementViewStateTests {

    /// 驗證付款方式與分類依原順序對映，刪除確認帶出名稱
    @Test("清單、分類與刪除確認逐一對映成畫面值")
    func init_有付款方式與刪除確認_欄位逐一對映() {
        // Given
        let state = makeState(
            content: SharedContent.Loaded(
                items: [
                    makeItem(name: "無卡分期", isCardless: true),
                    makeItem(name: "銀行匯款", isBankTransfer: true),
                ],
                isRefreshFailed: false
            ),
            deletionCandidate: "無卡分期"
        )

        // When
        let viewState = PaymentMethodManagementViewState(state)

        // Then
        #expect(
            viewState == PaymentMethodManagementViewState(
                form: nil,
                paymentMethods: [
                    PaymentMethodInfo(name: "無卡分期", isCardless: true, isBankTransfer: false),
                    PaymentMethodInfo(name: "銀行匯款", isCardless: false, isBankTransfer: true),
                ],
                hasLoaded: true,
                hasLoadFailed: false,
                deletionCandidate: "無卡分期",
                notice: nil
            )
        )
        #expect(viewState.names == ["無卡分期", "銀行匯款"])
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    // spectra-scenario: lookup-management / Items have not been read yet
    /// 驗證載入中與第一次讀取失敗時還沒讀到主檔，和讀到空的主檔不同；之後的失敗保留讀過的項目
    @Test("還沒讀到、讀取失敗與讀到空的主檔各自分開")
    func init_各種清單內容_決定項目與讀取結果() {
        // Given
        let contents: [any SharedContent] = [
            SharedContent.Loading.shared,
            SharedContent.Failed.shared,
            SharedContent.Loaded(items: [makeItem(name: "信用卡")], isRefreshFailed: true),
            SharedContent.Loaded(items: [], isRefreshFailed: false),
        ]

        // When
        let viewStates = contents.map { PaymentMethodManagementViewState(makeState(content: $0)) }

        // Then
        #expect(viewStates.map(\.names) == [[], [], ["信用卡"], []])
        #expect(viewStates.map(\.hasLoaded) == [false, false, true, true])
        #expect(viewStates.map(\.hasLoadFailed) == [false, true, true, false])
    }

    // spectra-scenario: lookup-management / Duplicate payment method names do not terminate the screen
    /// 驗證同名時顯示第一筆的分類，找不到名稱時沒有分類
    @Test("同名時取第一筆的分類，找不到時沒有分類")
    func classification_同名或找不到_取第一筆或沒有分類() {
        // Given
        let viewState = PaymentMethodManagementViewState.makeSample(
            paymentMethods: [
                PaymentMethodInfo(name: "轉帳", isCardless: false, isBankTransfer: true),
                PaymentMethodInfo(name: "轉帳", isCardless: true, isBankTransfer: false),
            ]
        )

        // When
        let classifications = [
            viewState.classification(for: "轉帳"),
            viewState.classification(for: "現金"),
        ]

        // Then
        #expect(
            classifications == [
                PaymentMethodFlags(isCardless: false, isBankTransfer: true),
                PaymentMethodFlags(isCardless: false, isBankTransfer: false),
            ]
        )
    }

    /// 驗證新增表單帶出名稱與兩個分類
    @Test("新增表單逐欄對映")
    func init_新增表單_欄位逐一對映() {
        // Given
        let form = SharedPresentation.lookups.LookupAddForm(
            hasClassification: true,
            name: "無卡分期",
            isCardless: true,
            isBankTransfer: false,
            isSaving: false,
            isDiscardConfirmationPresented: false,
            problem: nil
        )

        // When
        let viewState = PaymentMethodManagementViewState(
            makeState(form: SharedForm.Add(form: form))
        )

        // Then
        #expect(
            viewState.form == PaymentMethodManagementViewState.Form(
                kind: .addition,
                name: "無卡分期",
                isCardless: true,
                isBankTransfer: false,
                canSubmit: true,
                isSaving: false,
                hasUnsavedChanges: true,
                isDiscardConfirmationPresented: false,
                correctionOrderCount: nil,
                problem: nil
            )
        )
        #expect(viewState.form?.isCardless == true)
        #expect(viewState.form?.isBankTransfer == false)
    }

    // spectra-scenario: lookup-management / Confirmation states the blast radius
    /// 驗證等待確認更正時表單仍開著並保留輸入，帶出要重新計算的訂單筆數
    @Test("等待確認更正時表單保留輸入，帶出訂單筆數")
    func init_等待確認更正_表單保留輸入並帶出筆數() {
        // Given
        let form = makeEditForm(
            name: "轉帳",
            isBankTransfer: true,
            correction: SharedPresentation.lookups.paymentmethods.PaymentMethodCorrection(
                affectedOrderCount: 30
            )
        )

        // When
        let viewState = PaymentMethodManagementViewState(
            makeState(form: SharedForm.Edit(form: form))
        )

        // Then
        #expect(viewState.form?.correctionOrderCount == 30)
        #expect(
            viewState.form == PaymentMethodManagementViewState.Form(
                kind: .editing,
                name: "轉帳",
                isCardless: false,
                isBankTransfer: true,
                canSubmit: true,
                isSaving: false,
                hasUnsavedChanges: true,
                isDiscardConfirmationPresented: false,
                correctionOrderCount: 30,
                problem: nil
            )
        )
    }

    /// 驗證內容已在別處修改時表單保留輸入、不能再送出，並帶出原因
    @Test("內容已在別處修改時表單帶出原因而且不能送出")
    func init_編輯表單的內容過期_帶出原因且不能送出() {
        // Given
        let form = makeEditForm(name: "轉帳", isBankTransfer: false, problem: .CHANGED_ELSEWHERE)

        // When
        let viewState = PaymentMethodManagementViewState(
            makeState(form: SharedForm.Edit(form: form))
        )

        // Then
        #expect(
            viewState.form == PaymentMethodManagementViewState.Form(
                kind: .editing,
                name: "轉帳",
                isCardless: false,
                isBankTransfer: false,
                canSubmit: false,
                isSaving: false,
                hasUnsavedChanges: true,
                isDiscardConfirmationPresented: false,
                correctionOrderCount: nil,
                problem: .changedElsewhere
            )
        )
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    /// 驗證共用模組的三種通知各對映成自己的文字
    @Test("三種通知各自顯示對應的文字")
    func init_三種通知_顯示對應文字() {
        // Given
        let states = [
            makeState(notice: .DELETE_FAILED),
            makeState(notice: .OPEN_FAILED),
            makeState(notice: .REMOVED_ELSEWHERE),
            makeState(notice: nil),
        ]

        // When
        let notices = states.map { PaymentMethodManagementViewState($0).notice }

        // Then
        #expect(notices == [.deleteFailed, .openFailed, .removedElsewhere, nil])
        #expect(
            notices.map { $0.map { AppLanguage.traditionalChinese.resolve($0.message) } } == [
                "刪除失敗，請稍後再試。",
                "無法讀取這項內容，請再試一次。",
                "這個項目已經刪除。",
                nil,
            ]
        )
    }

    /// 驗證載入最新內容改變名稱後仍是同一張表單，sheet 才不會重新呈現
    @Test("表單內容改變時識別值不變")
    func formID_載入最新內容後_識別值不變() {
        // Given
        let forms: [PaymentMethodManagementViewState.Form] = [
            .makeSample(kind: .editing, name: "Line Pay", problem: .changedElsewhere),
            .makeSample(kind: .editing, name: "LINE Pay"),
            .makeSample(kind: .addition),
        ]

        // When
        let ids = forms.map(\.id)

        // Then
        #expect(ids == [.editing, .editing, .addition])
    }

    /// 驗證表單 (包括等待確認更正時)、刪除確認與通知任一個呈現時都算正在呈現，讓其他提示等它們關閉
    @Test("表單、更正確認、刪除確認或通知任一個都算正在呈現")
    func isPresentingModal_各種呈現_只有都沒有時為否() {
        // Given
        let viewStates: [PaymentMethodManagementViewState] = [
            .makeSample(form: .makeSample(kind: .addition)),
            .makeSample(
                form: .makeSample(kind: .editing, name: "信用卡", correctionOrderCount: 2)
            ),
            .makeSample(deletionCandidate: "信用卡"),
            .makeSample(notice: .openFailed),
            .sample,
        ]

        // When
        let results = viewStates.map(\.isPresentingModal)

        // Then
        #expect(results == [true, true, true, true, false])
    }

    /// 驗證表單還開著時焦點不變，表單關閉時收起鍵盤
    @Test("表單還開著時焦點不變，關閉時收起鍵盤")
    func resolvedFocus_表單開著與關閉_保留或收起鍵盤() {
        // Given
        let opened = PaymentMethodManagementViewState.makeSample(
            form: .makeSample(kind: .editing, name: "信用卡")
        )
        let correcting = PaymentMethodManagementViewState.makeSample(
            form: .makeSample(
                kind: .editing,
                name: "信用卡",
                isCardless: true,
                correctionOrderCount: 2
            )
        )
        let closed = PaymentMethodManagementViewState.makeSample()

        // When
        let focuses = [
            correcting.resolvedFocus(from: opened, current: .name),
            opened.resolvedFocus(from: closed, current: nil),
            closed.resolvedFocus(from: opened, current: .name),
        ]

        // Then
        #expect(focuses == [.name, nil, nil])
    }
}

// MARK: - Nested Types

private extension PaymentMethodManagementViewStateTests {

    /// 共用模組的清單內容
    typealias SharedContent
        = SharedPresentation.lookups.paymentmethods.PaymentMethodManagementContent

    /// 共用模組的表單
    typealias SharedForm = SharedPresentation.lookups.paymentmethods.PaymentMethodManagementForm
}

// MARK: - Private Method

private extension PaymentMethodManagementViewStateTests {

    /// 建立共用模組的狀態，沒有指定的欄位和讀到空的主檔時相同
    ///
    /// - Parameters:
    ///   - content: 清單內容，沒有指定時是讀到空的主檔
    ///   - form: 開啟中的表單
    ///   - deletionCandidate: 正在確認刪除的名稱
    ///   - notice: 要告知的失敗
    /// - Returns: 共用模組的狀態
    func makeState(
        content: (any SharedContent)? = nil,
        form: (any SharedForm)? = nil,
        deletionCandidate: String? = nil,
        notice: SharedPresentation.lookups.LookupNotice? = nil
    ) -> SharedPresentation.lookups.paymentmethods.PaymentMethodManagementState {
        SharedPresentation.lookups.paymentmethods.PaymentMethodManagementState(
            content: content ?? SharedContent.Loaded(items: [], isRefreshFailed: false),
            form: form,
            deletionCandidate: deletionCandidate,
            notice: notice
        )
    }

    /// 建立共用模組的清單一列
    ///
    /// - Parameters:
    ///   - name: 付款方式名稱
    ///   - isCardless: 無卡分類
    ///   - isBankTransfer: 銀行匯款分類
    /// - Returns: 共用模組的清單一列
    func makeItem(
        name: String,
        isCardless: Bool = false,
        isBankTransfer: Bool = false
    ) -> SharedPresentation.lookups.paymentmethods.PaymentMethodRow {
        SharedPresentation.lookups.paymentmethods.PaymentMethodRow(
            name: name,
            isCardless: isCardless,
            isBankTransfer: isBankTransfer
        )
    }

    /// 建立共用模組的編輯表單，開啟時的內容是沒有分類的「信用卡」
    ///
    /// - Parameters:
    ///   - name: 輸入中的名稱
    ///   - isBankTransfer: 輸入中的銀行匯款分類
    ///   - correction: 等待確認的更正
    ///   - problem: 沒有存成功的原因
    /// - Returns: 共用模組的編輯表單
    func makeEditForm(
        name: String,
        isBankTransfer: Bool,
        correction: SharedPresentation.lookups.paymentmethods.PaymentMethodCorrection? = nil,
        problem: SharedPresentation.lookups.LookupFormProblem? = nil
    ) -> SharedPresentation.lookups.paymentmethods.PaymentMethodEditForm {
        SharedPresentation.lookups.paymentmethods.PaymentMethodEditForm(
            originalName: "信用卡",
            originalIsCardless: false,
            originalIsBankTransfer: false,
            name: name,
            isCardless: false,
            isBankTransfer: isBankTransfer,
            isSaving: false,
            isDiscardConfirmationPresented: false,
            correction: correction,
            problem: problem
        )
    }
}
