//
//  FeeItemEditForm.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 新增或編輯費用項目的表單顯示的值
struct FeeItemEditForm: Equatable, Sendable {

    // MARK: - Properties

    /// 編輯前的名稱；新增時為 `nil`
    let originalName: String?

    /// 輸入中的名稱
    let name: String

    /// 計算方式，決定 `value` 的單位
    let calculation: FeeCalculation

    /// 比例的計算基準，只在 `showsRateBase` 時顯示
    let rateBase: FeeRateBase

    /// 是否顯示比例基準欄位
    let showsRateBase: Bool

    /// 尾數處理方式
    let rounding: FeeRounding

    /// 預設值欄的內容：比例是百分比 (5 代表 5%)，固定金額是新台幣金額；讀不懂時為 `nil`
    let value: Decimal?

    /// 新訂單是否自動帶入
    let appliesToNewOrders: Bool

    /// 是否可以送出
    let canSubmit: Bool

    /// 是否正在存檔，存檔中不能關閉表單
    let isSaving: Bool

    /// 是否有還沒儲存的變更
    let hasUnsavedChanges: Bool

    /// 是否正在確認捨棄變更
    let isDiscardConfirmationPresented: Bool

    /// 是否正在詢問要不要併入同名的費用項目
    let isMergeConfirmationPresented: Bool

    /// 送出被業務規則擋下的原因；沒有時為 `nil`
    let rejection: FeeItemRejection?

    /// 沒有存成功、而且和業務規則無關的原因；沒有時為 `nil`
    let problem: LookupFormProblem?
}

// MARK: - Init

extension FeeItemEditForm {

    /// 由開啟中的表單建立；新增與編輯的欄位相同，以 `originalName` 分辨
    ///
    /// - Parameters:
    ///   - form: 共用模組開啟中的表單
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ form: any SharedPresentation.lookups.feeitems.FeeItemManagementForm,
        reader: SharedFieldReader
    ) {
        switch form.sealedType() {
        case .add(let addition):
            self.init(addition.value.form, reader: reader)

        case .edit(let editing):
            self.init(editing.value.form, reader: reader)
        }
    }

    /// 由共用模組的表單欄位建立
    ///
    /// - Parameters:
    ///   - form: 共用模組的表單欄位
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ form: SharedPresentation.lookups.feeitems.FeeItemForm, reader: SharedFieldReader) {
        self.init(
            originalName: form.originalName,
            name: form.name,
            calculation: FeeCalculation(form.calculation),
            rateBase: FeeRateBase(form.rateBase),
            showsRateBase: form.showsRateBase,
            rounding: FeeRounding(form.rounding),
            value: reader.decimal(form.value, field: "form.value"),
            appliesToNewOrders: form.appliesToNewOrders,
            canSubmit: form.canSubmit,
            isSaving: form.isSaving,
            hasUnsavedChanges: form.hasUnsavedChanges,
            isDiscardConfirmationPresented: form.isDiscardConfirmationPresented,
            isMergeConfirmationPresented: form.isMergeConfirmationPresented,
            rejection: form.rejection.map { FeeItemRejection($0) },
            problem: form.problem.map { LookupFormProblem($0) }
        )
    }
}

// MARK: - Identifiable

extension FeeItemEditForm: Identifiable {

    /// 以編輯前的名稱為識別值，載入最新內容後仍是同一張表單
    var id: String? {
        originalName
    }
}

// MARK: - Computed Properties

extension FeeItemEditForm {

    /// 導覽列標題，新增或編輯費用項目
    var title: LocalizedStringResource {
        originalName == nil
            ? LookupCatalogKind.feeItem.addFormTitle
            : "orders.lookup.label.editFeeItem"
    }

    /// 提交按鈕的無障礙標籤，新增或儲存
    var submitTitle: LocalizedStringResource {
        originalName == nil ? "orders.list.button.add" : "orders.edit.button.save"
    }

    /// 寫入失敗時顯示的文字
    var saveFailedMessage: LocalizedStringResource {
        originalName == nil
            ? "orders.lookup.message.itemAdditionFailed"
            : "orders.lookup.message.feeItemUpdateFailed"
    }

    /// 是否阻擋下滑關閉：有未儲存的變更要先確認，存檔中不能關閉
    var isDismissDisabled: Bool {
        hasUnsavedChanges || isSaving
    }

    #if DEBUG

    /// Preview 使用的固定內容，編輯一筆比例費用
    static var sample: FeeItemEditForm {
        makeSample(
            originalName: "平台手續費",
            name: "平台手續費",
            calculation: .rate,
            value: 5
        )
    }

    #endif
}

// MARK: - Internal Method

extension FeeItemEditForm {

    /// 表單捲動與朗讀用的說明；沒有存成功的原因優先於業務規則的原因
    ///
    /// - Parameter locale: App 語言的 `locale`
    /// - Returns: 正在說明的原因；沒有時為 `nil`
    func problemNotice(locale: Locale) -> BLFormProblemNotice? {
        if let problem {
            return problem.notice(saveFailedMessage: saveFailedMessage, locale: locale)
        }
        return rejection.map {
            BLFormProblemNotice(
                reason: .inputRejected,
                message: AppLanguage.resolve(
                    $0.localizedMessage(locale: locale),
                    locale: locale
                )
            )
        }
    }

    #if DEBUG

    /// 建立 Preview、畫面快照與測試使用的固定內容，沒有指定的欄位和剛開啟的新增表單相同
    ///
    /// - Parameters:
    ///   - originalName: 編輯前的名稱；新增時為 `nil`
    ///   - name: 輸入中的名稱
    ///   - calculation: 計算方式，比例時顯示比例基準
    ///   - value: 預設值欄的內容
    ///   - isSaving: 是否正在存檔
    ///   - hasUnsavedChanges: 是否有還沒儲存的變更
    ///   - isDiscardConfirmationPresented: 是否正在確認捨棄變更
    ///   - isMergeConfirmationPresented: 是否正在詢問合併
    ///   - rejection: 送出被業務規則擋下的原因
    ///   - problem: 沒有存成功的其他原因
    /// - Returns: 固定內容
    static func makeSample(
        originalName: String? = nil,
        name: String = "",
        calculation: FeeCalculation = .fixedAmount,
        value: Decimal? = 0,
        isSaving: Bool = false,
        hasUnsavedChanges: Bool = false,
        isDiscardConfirmationPresented: Bool = false,
        isMergeConfirmationPresented: Bool = false,
        rejection: FeeItemRejection? = nil,
        problem: LookupFormProblem? = nil
    ) -> FeeItemEditForm {
        FeeItemEditForm(
            originalName: originalName,
            name: name,
            calculation: calculation,
            rateBase: .chargedAmount,
            showsRateBase: calculation == .rate,
            rounding: .unrounded,
            value: value,
            appliesToNewOrders: false,
            canSubmit: !isSaving && (problem == nil || problem == .saveFailed),
            isSaving: isSaving,
            hasUnsavedChanges: hasUnsavedChanges,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            isMergeConfirmationPresented: isMergeConfirmationPresented,
            rejection: rejection,
            problem: problem
        )
    }

    #endif
}
