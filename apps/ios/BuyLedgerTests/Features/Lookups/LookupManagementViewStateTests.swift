//
//  LookupManagementViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `LookupManagementViewState` 的單元測試，涵蓋共用狀態的對映、呈現規則與焦點規則
@MainActor
struct LookupManagementViewStateTests {

    /// 驗證讀到的名稱依原順序顯示，刪除確認帶出項目名稱
    @Test("清單與刪除確認逐一對映成畫面值")
    func init_有項目與刪除確認_欄位逐一對映() {
        // Given
        let state = makeState(
            content: SharedContent.Loaded(names: ["美妝", "服飾"], isRefreshFailed: false),
            deletionCandidate: "服飾"
        )

        // When
        let viewState = LookupManagementViewState(state)

        // Then
        #expect(
            viewState == LookupManagementViewState(
                form: nil,
                names: ["美妝", "服飾"],
                hasLoaded: true,
                hasLoadFailed: false,
                deletionCandidate: "服飾",
                notice: nil
            )
        )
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
            SharedContent.Loaded(names: ["服飾"], isRefreshFailed: true),
            SharedContent.Loaded(names: [], isRefreshFailed: false),
        ]

        // When
        let viewStates = contents.map { LookupManagementViewState(makeState(content: $0)) }

        // Then
        #expect(viewStates.map(\.names) == [[], [], ["服飾"], []])
        #expect(viewStates.map(\.hasLoaded) == [false, false, true, true])
        #expect(viewStates.map(\.hasLoadFailed) == [false, true, true, false])
    }

    /// 驗證新增表單逐欄對映，輸入名稱後可以送出而且有未儲存的輸入
    @Test("新增表單逐欄對映")
    func init_新增表單_欄位逐一對映() {
        // Given
        let form = SharedPresentation.lookups.LookupAddForm(
            hasClassification: false,
            name: "精品",
            isCardless: false,
            isBankTransfer: false,
            isSaving: false,
            isDiscardConfirmationPresented: true,
            problem: .SAVE_FAILED
        )

        // When
        let viewState = LookupManagementViewState(makeState(form: SharedForm.Add(form: form)))

        // Then
        #expect(
            viewState.form == .addition(
                LookupAddForm(
                    name: "精品",
                    isCardless: false,
                    isBankTransfer: false,
                    canSubmit: true,
                    isSaving: false,
                    hasUnsavedChanges: true,
                    isDiscardConfirmationPresented: true,
                    problem: .saveFailed
                )
            )
        )
    }

    /// 驗證改名表單逐欄對映，存檔中不能再送出
    @Test("改名表單逐欄對映，存檔中不能再送出")
    func init_存檔中的改名表單_欄位逐一對映() {
        // Given
        let form = SharedPresentation.lookups.management.LookupRenameForm(
            originalName: "服飾",
            name: "衣服",
            isSaving: true,
            isDiscardConfirmationPresented: false,
            problem: nil
        )

        // When
        let viewState = LookupManagementViewState(makeState(form: SharedForm.Rename(form: form)))

        // Then
        #expect(
            viewState.form == .renaming(
                LookupRenameForm(
                    originalName: "服飾",
                    name: "衣服",
                    canSubmit: false,
                    isSaving: true,
                    hasUnsavedChanges: true,
                    isDiscardConfirmationPresented: false,
                    problem: nil
                )
            )
        )
        #expect(viewState.form?.name == "衣服")
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    /// 驗證刪除失敗的通知顯示刪除失敗的文字
    @Test("刪除失敗的通知顯示對應的文字")
    func init_刪除失敗_通知顯示對應文字() {
        // Given
        let state = makeState(notice: .DELETE_FAILED)

        // When
        let notice = LookupManagementViewState(state).notice

        // Then
        #expect(notice == .deleteFailed)
        #expect(
            notice.map { AppLanguage.traditionalChinese.resolve($0.message) }
                == "刪除失敗，請稍後再試。"
        )
    }

    /// 驗證輸入與存檔狀態改變時表單的識別值不變，sheet 才不會重新呈現
    @Test("輸入與存檔時表單的識別值不變")
    func formID_輸入與存檔中_識別值不變() {
        // Given
        let additions: [LookupManagementViewState.Form] = [
            .addition(.makeSample()),
            .addition(.makeSample(name: "精品", isSaving: true)),
        ]
        let renamings: [LookupManagementViewState.Form] = [
            .renaming(.makeSample(originalName: "服飾")),
            .renaming(.makeSample(originalName: "服飾", name: "衣服", problem: .saveFailed)),
        ]

        // When
        let additionIDs = Set(additions.map(\.id))
        let renamingIDs = Set(renamings.map(\.id))

        // Then
        #expect(additionIDs.count == 1)
        #expect(renamingIDs.count == 1)
        #expect(additionIDs.isDisjoint(with: renamingIDs))
    }

    /// 驗證表單、刪除確認與通知任一個呈現時都算正在呈現，讓其他提示等它們關閉
    @Test("表單、刪除確認或通知任一個都算正在呈現")
    func isPresentingModal_各種呈現_只有都沒有時為否() {
        // Given
        let viewStates: [LookupManagementViewState] = [
            .makeSample(form: .addition(.makeSample())),
            .makeSample(deletionCandidate: "服飾"),
            .makeSample(notice: .deleteFailed),
            .sample,
        ]

        // When
        let results = viewStates.map(\.isPresentingModal)

        // Then
        #expect(results == [true, true, true, false])
    }

    /// 驗證表單還開著時焦點不變，表單關閉時收起鍵盤
    @Test("表單還開著時焦點不變，關閉時收起鍵盤")
    func resolvedFocus_表單開著與關閉_保留或收起鍵盤() {
        // Given
        let opened = LookupManagementViewState.makeSample(form: .addition(.makeSample()))
        let discarding = LookupManagementViewState.makeSample(
            form: .addition(.makeSample(name: "精品", isDiscardConfirmationPresented: true))
        )
        let closed = LookupManagementViewState.makeSample()

        // When
        let focuses = [
            discarding.resolvedFocus(from: opened, current: .name),
            opened.resolvedFocus(from: closed, current: nil),
            closed.resolvedFocus(from: opened, current: .name),
        ]

        // Then
        #expect(focuses == [.name, nil, nil])
    }
}

// MARK: - Nested Types

private extension LookupManagementViewStateTests {

    /// 共用模組的清單內容
    typealias SharedContent = SharedPresentation.lookups.management.LookupManagementContent

    /// 共用模組的表單
    typealias SharedForm = SharedPresentation.lookups.management.LookupManagementForm
}

// MARK: - Private Method

private extension LookupManagementViewStateTests {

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
        notice: SharedPresentation.lookups.management.LookupManagementNotice? = nil
    ) -> SharedPresentation.lookups.management.LookupManagementState {
        SharedPresentation.lookups.management.LookupManagementState(
            content: content ?? SharedContent.Loaded(names: [], isRefreshFailed: false),
            form: form,
            deletionCandidate: deletionCandidate,
            notice: notice
        )
    }
}
