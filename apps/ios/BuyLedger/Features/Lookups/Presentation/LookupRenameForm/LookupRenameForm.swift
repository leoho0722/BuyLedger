//
//  LookupRenameForm.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 商品類別與對帳狀態的改名表單顯示的值
struct LookupRenameForm: Equatable, Sendable {

    // MARK: - Properties

    /// 開啟表單時的名稱
    let originalName: String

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

// MARK: - Init

extension LookupRenameForm {

    /// 由共用模組的改名表單建立
    ///
    /// - Parameter form: 共用模組的改名表單
    init(_ form: SharedPresentation.lookups.management.LookupRenameForm) {
        self.init(
            originalName: form.originalName,
            name: form.name,
            canSubmit: form.canSubmit,
            isSaving: form.isSaving,
            hasUnsavedChanges: form.hasUnsavedChanges,
            isDiscardConfirmationPresented: form.isDiscardConfirmationPresented,
            problem: form.problem.map { LookupFormProblem($0) }
        )
    }
}

// MARK: - Computed Properties

extension LookupRenameForm {

    /// 寫入失敗時顯示的文字
    var saveFailedMessage: LocalizedStringResource {
        "orders.lookup.message.itemRenamedTry"
    }
}

#if DEBUG

// MARK: - Internal Method

extension LookupRenameForm {

    /// 建立 Preview 與測試使用的固定內容，沒有指定的欄位和剛開啟的表單相同
    ///
    /// - Parameters:
    ///   - originalName: 開啟表單時的名稱
    ///   - name: 輸入中的名稱，沒有指定時和 `originalName` 相同
    ///   - canSubmit: 是否可以送出
    ///   - isSaving: 是否正在存檔
    ///   - hasUnsavedChanges: 是否有還沒儲存的輸入
    ///   - isDiscardConfirmationPresented: 是否正在確認捨棄輸入
    ///   - problem: 沒有存成功的原因
    /// - Returns: 固定內容
    static func makeSample(
        originalName: String,
        name: String? = nil,
        canSubmit: Bool = false,
        isSaving: Bool = false,
        hasUnsavedChanges: Bool = false,
        isDiscardConfirmationPresented: Bool = false,
        problem: LookupFormProblem? = nil
    ) -> LookupRenameForm {
        LookupRenameForm(
            originalName: originalName,
            name: name ?? originalName,
            canSubmit: canSubmit,
            isSaving: isSaving,
            hasUnsavedChanges: hasUnsavedChanges,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            problem: problem
        )
    }
}

#endif
