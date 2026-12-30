//
//  LookupManagementViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 商品類別與對帳狀態管理畫面顯示的值，由共用模組的主檔管理狀態對映
struct LookupManagementViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 開啟中的新增或編輯表單；宣告在第一個，每次按鍵都不同，比較相等時不必比到清單
    let form: Form?

    /// 主檔項目的名稱
    let names: [String]

    /// 是否已經讀到主檔；還沒讀到時清單沒有項目，但不代表主檔是空的
    let hasLoaded: Bool

    /// 最近一次讀取主檔是否失敗
    let hasLoadFailed: Bool

    /// 正在確認刪除的項目名稱；沒有時為 `nil`
    let deletionCandidate: String?

    /// 要告知使用者的失敗；沒有時為 `nil`，表單開著時也可能有值
    let notice: LookupNotice?
}

// MARK: - Init

extension LookupManagementViewState {

    /// 由共用模組的主檔管理狀態建立
    ///
    /// - Parameter state: 共用模組的主檔管理狀態
    init(_ state: SharedPresentation.lookups.management.LookupManagementState) {
        let content = Content(state.content)
        self.init(
            form: state.form.map { Form($0) },
            names: content.names,
            hasLoaded: content.hasLoaded,
            hasLoadFailed: content.hasLoadFailed,
            deletionCandidate: state.deletionCandidate,
            notice: state.notice.map { LookupNotice($0) }
        )
    }
}

// MARK: - Nested Types

extension LookupManagementViewState {

    /// 開啟中的表單，新增與改名的欄位相同，以 `originalName` 分辨
    struct Form: Equatable, Sendable {

        /// 開啟表單時的名稱；新增時為 `nil`
        let originalName: String?

        /// 輸入中的名稱
        let name: String

        /// 是否可以送出
        let canSubmit: Bool

        /// 是否正在存檔，存檔中不能關閉表單
        let isSaving: Bool

        /// 是否有還沒儲存的輸入
        let hasUnsavedChanges: Bool

        /// 是否正在確認捨棄輸入
        let isDiscardConfirmationPresented: Bool

        /// 沒有存成功的原因；沒有時為 `nil`
        let problem: LookupFormProblem?
    }

    /// 表單中可以取得鍵盤焦點的輸入欄
    enum FocusedField: Hashable, Sendable {

        /// 名稱欄
        case name
    }
}

private extension LookupManagementViewState {

    /// 清單區塊顯示的值
    struct Content {

        /// 主檔項目的名稱
        let names: [String]

        /// 是否已經讀到主檔
        let hasLoaded: Bool

        /// 最近一次讀取主檔是否失敗
        let hasLoadFailed: Bool

        /// 由共用模組的清單內容建立；還沒讀到時沒有項目
        ///
        /// - Parameter content: 共用模組的清單內容
        init(_ content: any SharedPresentation.lookups.management.LookupManagementContent) {
            switch content.sealedType() {
            case .loading:
                names = []
                hasLoaded = false
                hasLoadFailed = false

            case .failed:
                names = []
                hasLoaded = false
                hasLoadFailed = true

            case .loaded(let loaded):
                names = loaded.value.items
                hasLoaded = true
                hasLoadFailed = loaded.value.isRefreshFailed
            }
        }
    }
}

extension LookupManagementViewState.Form {

    /// 由共用模組的表單建立
    ///
    /// - Parameter form: 共用模組的表單
    init(_ form: any SharedPresentation.lookups.management.LookupManagementForm) {
        switch form.sealedType() {
        case .add(let addition):
            let shared = addition.value.form
            self.init(
                originalName: nil,
                name: shared.name,
                canSubmit: shared.canSubmit,
                isSaving: shared.isSaving,
                hasUnsavedChanges: shared.hasUnsavedChanges,
                isDiscardConfirmationPresented: shared.isDiscardConfirmationPresented,
                problem: shared.problem.map { LookupFormProblem($0) }
            )

        case .edit(let editing):
            let shared = editing.value.form
            self.init(
                originalName: shared.originalName,
                name: shared.name,
                canSubmit: shared.canSubmit,
                isSaving: shared.isSaving,
                hasUnsavedChanges: shared.hasUnsavedChanges,
                isDiscardConfirmationPresented: shared.isDiscardConfirmationPresented,
                problem: shared.problem.map { LookupFormProblem($0) }
            )
        }
    }

    /// 提交按鈕顯示的文字
    var submitTitle: LocalizedStringResource {
        guard originalName != nil else { return "orders.list.button.add" }
        return "orders.edit.button.save"
    }

    /// 寫入失敗時顯示的文字
    var saveFailedMessage: LocalizedStringResource {
        guard originalName != nil else { return "orders.lookup.message.itemAddedTry" }
        return "orders.lookup.message.itemRenamedTry"
    }

    #if DEBUG

    /// 建立 Preview 與測試使用的固定內容，沒有指定的欄位和剛開啟的表單相同
    ///
    /// - Parameters:
    ///   - originalName: 開啟表單時的名稱，新增時為 `nil`
    ///   - name: 輸入中的名稱，沒有指定時和 `originalName` 相同，新增時為空白
    ///   - canSubmit: 是否可以送出
    ///   - isSaving: 是否正在存檔
    ///   - hasUnsavedChanges: 是否有還沒儲存的輸入
    ///   - isDiscardConfirmationPresented: 是否正在確認捨棄輸入
    ///   - problem: 沒有存成功的原因
    /// - Returns: 固定內容
    static func makeSample(
        originalName: String? = nil,
        name: String? = nil,
        canSubmit: Bool = false,
        isSaving: Bool = false,
        hasUnsavedChanges: Bool = false,
        isDiscardConfirmationPresented: Bool = false,
        problem: LookupFormProblem? = nil
    ) -> Self {
        Self(
            originalName: originalName,
            name: name ?? originalName ?? "",
            canSubmit: canSubmit,
            isSaving: isSaving,
            hasUnsavedChanges: hasUnsavedChanges,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            problem: problem
        )
    }

    #endif
}

// MARK: - Identifiable

extension LookupManagementViewState.Form: Identifiable {

    /// 以編輯前的名稱為識別值，新增時為 `nil`
    var id: String? {
        originalName
    }
}

// MARK: - Computed Properties

extension LookupManagementViewState {

    /// 表單、刪除確認或通知其中一個正在呈現
    var isPresentingModal: Bool {
        form != nil || deletionCandidate != nil || notice != nil
    }

    #if DEBUG

    /// Preview 使用的固定內容，三個商品類別
    static var sample: LookupManagementViewState {
        makeSample(names: ["服飾", "美妝", "精品"])
    }

    #endif
}

// MARK: - Internal Method

extension LookupManagementViewState {

    /// 表單關閉時收起鍵盤，其他改變不影響焦點
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄，`nil` 時收起鍵盤
    func resolvedFocus(from previous: Self, current: FocusedField?) -> FocusedField? {
        form == nil ? nil : current
    }

    #if DEBUG

    /// 建立 Preview、畫面快照與測試使用的固定內容，沒有指定的欄位和讀到空的主檔時相同
    ///
    /// - Parameters:
    ///   - form: 開啟中的表單
    ///   - names: 主檔項目的名稱
    ///   - hasLoaded: 是否已經讀到主檔
    ///   - hasLoadFailed: 最近一次讀取是否失敗
    ///   - deletionCandidate: 正在確認刪除的項目名稱
    ///   - notice: 要告知使用者的失敗
    /// - Returns: 固定內容
    static func makeSample(
        form: Form? = nil,
        names: [String] = [],
        hasLoaded: Bool = true,
        hasLoadFailed: Bool = false,
        deletionCandidate: String? = nil,
        notice: LookupNotice? = nil
    ) -> LookupManagementViewState {
        LookupManagementViewState(
            form: form,
            names: names,
            hasLoaded: hasLoaded,
            hasLoadFailed: hasLoadFailed,
            deletionCandidate: deletionCandidate,
            notice: notice
        )
    }

    #endif
}
