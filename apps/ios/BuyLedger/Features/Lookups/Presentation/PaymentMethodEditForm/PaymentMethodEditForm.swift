//
//  PaymentMethodEditForm.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 付款方式的編輯表單顯示的值
struct PaymentMethodEditForm: Equatable, Sendable {

    // MARK: - Properties

    /// 輸入中的名稱
    let name: String

    /// 輸入中的無卡分類
    let isCardless: Bool

    /// 輸入中的銀行匯款分類
    let isBankTransfer: Bool

    /// 是否可以送出
    let canSubmit: Bool

    /// 是否正在存檔，存檔中不能關閉表單
    let isSaving: Bool

    /// 是否有還沒儲存的輸入
    let hasUnsavedChanges: Bool

    /// 是否正在確認捨棄輸入
    let isDiscardConfirmationPresented: Bool

    /// 等待確認的更正要重新計算的訂單筆數；沒有等待確認時為 `nil`
    let correctionOrderCount: Int?

    /// 沒有存成功的原因；沒有時為 `nil`
    let problem: LookupFormProblem?
}

// MARK: - Init

extension PaymentMethodEditForm {

    /// 由共用模組的編輯表單建立
    ///
    /// - Parameter form: 共用模組的編輯表單
    init(_ form: SharedPresentation.lookups.paymentmethods.PaymentMethodEditForm) {
        self.init(
            name: form.name,
            isCardless: form.isCardless,
            isBankTransfer: form.isBankTransfer,
            canSubmit: form.canSubmit,
            isSaving: form.isSaving,
            hasUnsavedChanges: form.hasUnsavedChanges,
            isDiscardConfirmationPresented: form.isDiscardConfirmationPresented,
            correctionOrderCount: form.correction.map { Int($0.affectedOrderCount) },
            problem: form.problem.map { LookupFormProblem($0) }
        )
    }
}

// MARK: - Computed Properties

extension PaymentMethodEditForm {

    /// 寫入失敗時顯示的文字
    var saveFailedMessage: LocalizedStringResource {
        "orders.lookup.message.paymentMethodEdit"
    }
}

#if DEBUG

// MARK: - Internal Method

extension PaymentMethodEditForm {

    /// 建立 Preview 與測試使用的固定內容，沒有指定的欄位和剛開啟的表單相同
    ///
    /// - Parameters:
    ///   - name: 輸入中的名稱
    ///   - isCardless: 輸入中的無卡分類
    ///   - isBankTransfer: 輸入中的銀行匯款分類
    ///   - canSubmit: 是否可以送出
    ///   - isSaving: 是否正在存檔
    ///   - hasUnsavedChanges: 是否有還沒儲存的輸入
    ///   - isDiscardConfirmationPresented: 是否正在確認捨棄輸入
    ///   - correctionOrderCount: 等待確認的更正要重新計算的訂單筆數
    ///   - problem: 沒有存成功的原因
    /// - Returns: 固定內容
    static func makeSample(
        name: String,
        isCardless: Bool = false,
        isBankTransfer: Bool = false,
        canSubmit: Bool = true,
        isSaving: Bool = false,
        hasUnsavedChanges: Bool = false,
        isDiscardConfirmationPresented: Bool = false,
        correctionOrderCount: Int? = nil,
        problem: LookupFormProblem? = nil
    ) -> PaymentMethodEditForm {
        PaymentMethodEditForm(
            name: name,
            isCardless: isCardless,
            isBankTransfer: isBankTransfer,
            canSubmit: canSubmit,
            isSaving: isSaving,
            hasUnsavedChanges: hasUnsavedChanges,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            correctionOrderCount: correctionOrderCount,
            problem: problem
        )
    }
}

#endif
