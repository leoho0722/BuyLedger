//
//  LookupAddForm.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單來源的新增表單顯示的值
struct LookupAddForm: Equatable, Sendable {

    // MARK: - Properties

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

extension LookupAddForm {

    /// 由共用模組的新增表單建立
    ///
    /// - Parameter form: 共用模組的新增表單
    init(_ form: SharedPresentation.lookups.LookupAddForm) {
        self.init(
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

extension LookupAddForm {

    /// 寫入失敗時顯示的文字
    var saveFailedMessage: LocalizedStringResource {
        "orders.lookup.message.itemAdditionFailed"
    }
}

#if DEBUG

// MARK: - Internal Method

extension LookupAddForm {

    /// 建立 Preview 與測試使用的固定內容，沒有指定的欄位和剛開啟的表單相同
    ///
    /// - Parameters:
    ///   - name: 輸入中的名稱
    ///   - canSubmit: 是否可以送出
    ///   - isSaving: 是否正在存檔
    ///   - hasUnsavedChanges: 是否有還沒儲存的輸入
    ///   - isDiscardConfirmationPresented: 是否正在確認捨棄輸入
    ///   - problem: 沒有存成功的原因
    /// - Returns: 固定內容
    static func makeSample(
        name: String = "",
        canSubmit: Bool = false,
        isSaving: Bool = false,
        hasUnsavedChanges: Bool = false,
        isDiscardConfirmationPresented: Bool = false,
        problem: LookupFormProblem? = nil
    ) -> LookupAddForm {
        LookupAddForm(
            name: name,
            canSubmit: canSubmit,
            isSaving: isSaving,
            hasUnsavedChanges: hasUnsavedChanges,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            problem: problem
        )
    }
}

#endif
