//
//  PaymentMethodManagementViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 付款方式管理畫面顯示的值，由共用模組的付款方式管理狀態對映
struct PaymentMethodManagementViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 開啟中的新增或編輯表單；宣告在第一個，每次按鍵都不同，比較相等時不必比到清單
    let form: Form?

    /// 清單顯示的付款方式與分類；同名的項目各自一列，分類都取第一筆
    let paymentMethods: [PaymentMethodInfo]

    /// 是否已經讀到主檔；還沒讀到時清單沒有項目，但不代表主檔是空的
    let hasLoaded: Bool

    /// 最近一次讀取主檔是否失敗
    let hasLoadFailed: Bool

    /// 正在確認刪除的付款方式名稱；沒有時為 `nil`
    let deletionCandidate: String?

    /// 要告知使用者的失敗；沒有時為 `nil`，表單開著時也可能有值
    let notice: LookupNotice?
}

// MARK: - Init

extension PaymentMethodManagementViewState {

    /// 由共用模組的付款方式管理狀態建立
    ///
    /// - Parameter state: 共用模組的付款方式管理狀態
    init(_ state: SharedPresentation.lookups.paymentmethods.PaymentMethodManagementState) {
        let content = Content(state.content)
        self.init(
            form: state.form.map { Form($0) },
            paymentMethods: content.paymentMethods,
            hasLoaded: content.hasLoaded,
            hasLoadFailed: content.hasLoadFailed,
            deletionCandidate: state.deletionCandidate,
            notice: state.notice.map { LookupNotice($0) }
        )
    }
}

// MARK: - Nested Types

extension PaymentMethodManagementViewState {

    /// 開啟中的表單，新增與編輯的欄位相同，以 `kind` 分辨
    struct Form: Equatable, Sendable {

        /// 表單的種類
        let kind: Kind

        /// 輸入中的名稱
        let name: String

        /// 輸入中的分類是否為無卡
        let isCardless: Bool

        /// 輸入中的分類是否為銀行匯款
        let isBankTransfer: Bool

        /// 是否可以送出
        let canSubmit: Bool

        /// 是否正在存檔，存檔中不能關閉表單
        let isSaving: Bool

        /// 是否有還沒儲存的輸入
        let hasUnsavedChanges: Bool

        /// 是否正在確認捨棄輸入
        let isDiscardConfirmationPresented: Bool

        /// 等待確認的更正要重新計算的訂單筆數；新增表單或沒有等待確認時為 `nil`
        let correctionOrderCount: Int?

        /// 沒有存成功的原因；沒有時為 `nil`
        let problem: LookupFormProblem?
    }

    /// 表單中可以取得鍵盤焦點的輸入欄
    enum FocusedField: Hashable, Sendable {

        /// 名稱欄
        case name
    }
}

private extension PaymentMethodManagementViewState {

    /// 清單區塊顯示的值
    struct Content {

        /// 清單顯示的付款方式與分類
        let paymentMethods: [PaymentMethodInfo]

        /// 是否已經讀到主檔
        let hasLoaded: Bool

        /// 最近一次讀取主檔是否失敗
        let hasLoadFailed: Bool

        /// 由共用模組的清單內容建立；還沒讀到時沒有項目
        ///
        /// - Parameter content: 共用模組的清單內容
        init(
            _ content: any SharedPresentation.lookups.paymentmethods.PaymentMethodManagementContent
        ) {
            switch content.sealedType() {
            case .loading:
                paymentMethods = []
                hasLoaded = false
                hasLoadFailed = false

            case .failed:
                paymentMethods = []
                hasLoaded = false
                hasLoadFailed = true

            case .loaded(let loaded):
                paymentMethods = loaded.value.items.map {
                    PaymentMethodInfo(
                        name: $0.name,
                        isCardless: $0.isCardless,
                        isBankTransfer: $0.isBankTransfer
                    )
                }
                hasLoaded = true
                hasLoadFailed = loaded.value.isRefreshFailed
            }
        }
    }
}

extension PaymentMethodManagementViewState.Form {

    /// 由共用模組的表單建立
    ///
    /// - Parameter form: 共用模組的表單
    init(_ form: any SharedPresentation.lookups.paymentmethods.PaymentMethodManagementForm) {
        switch form.sealedType() {
        case .add(let addition):
            let shared = addition.value.form
            self.init(
                kind: .addition,
                name: shared.name,
                isCardless: shared.isCardless,
                isBankTransfer: shared.isBankTransfer,
                canSubmit: shared.canSubmit,
                isSaving: shared.isSaving,
                hasUnsavedChanges: shared.hasUnsavedChanges,
                isDiscardConfirmationPresented: shared.isDiscardConfirmationPresented,
                correctionOrderCount: nil,
                problem: shared.problem.map { LookupFormProblem($0) }
            )

        case .edit(let editing):
            let shared = editing.value.form
            self.init(
                kind: .editing,
                name: shared.name,
                isCardless: shared.isCardless,
                isBankTransfer: shared.isBankTransfer,
                canSubmit: shared.canSubmit,
                isSaving: shared.isSaving,
                hasUnsavedChanges: shared.hasUnsavedChanges,
                isDiscardConfirmationPresented: shared.isDiscardConfirmationPresented,
                correctionOrderCount: shared.correction.map { Int($0.affectedOrderCount) },
                problem: shared.problem.map { LookupFormProblem($0) }
            )
        }
    }

    /// 表單的標題
    var title: LocalizedStringResource {
        switch kind {
        case .addition:
            return LookupCatalogKind.paymentMethod.addFormTitle

        case .editing:
            return "orders.lookup.label.editPaymentMethod"
        }
    }

    /// 表單下方的說明
    var message: LocalizedStringResource {
        switch kind {
        case .addition:
            return LookupCatalogKind.paymentMethod.addFormMessage

        case .editing:
            return "orders.lookup.message.editNameTags"
        }
    }

    /// 提交按鈕顯示的文字
    var submitTitle: LocalizedStringResource {
        switch kind {
        case .addition:
            return "orders.list.button.add"

        case .editing:
            return "orders.edit.button.save"
        }
    }

    /// 寫入失敗時顯示的文字
    var saveFailedMessage: LocalizedStringResource {
        switch kind {
        case .addition:
            return "orders.lookup.message.itemAdditionFailed"

        case .editing:
            return "orders.lookup.message.paymentMethodUpdateFailed"
        }
    }

    #if DEBUG

    /// 建立 Preview 與測試使用的固定內容，沒有指定的欄位和剛開啟的表單相同
    ///
    /// - Parameters:
    ///   - kind: 表單的種類
    ///   - name: 輸入中的名稱
    ///   - isCardless: 輸入中的無卡分類
    ///   - isBankTransfer: 輸入中的銀行匯款分類
    ///   - canSubmit: 是否可以送出，沒有指定時編輯表單可以送出、新增表單不能
    ///   - isSaving: 是否正在存檔
    ///   - hasUnsavedChanges: 是否有還沒儲存的輸入
    ///   - isDiscardConfirmationPresented: 是否正在確認捨棄輸入
    ///   - correctionOrderCount: 等待確認的更正要重新計算的訂單筆數
    ///   - problem: 沒有存成功的原因
    /// - Returns: 固定內容
    static func makeSample(
        kind: Kind,
        name: String = "",
        isCardless: Bool = false,
        isBankTransfer: Bool = false,
        canSubmit: Bool? = nil,
        isSaving: Bool = false,
        hasUnsavedChanges: Bool = false,
        isDiscardConfirmationPresented: Bool = false,
        correctionOrderCount: Int? = nil,
        problem: LookupFormProblem? = nil
    ) -> Self {
        Self(
            kind: kind,
            name: name,
            isCardless: isCardless,
            isBankTransfer: isBankTransfer,
            canSubmit: canSubmit ?? (kind == .editing),
            isSaving: isSaving,
            hasUnsavedChanges: hasUnsavedChanges,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            correctionOrderCount: correctionOrderCount,
            problem: problem
        )
    }

    #endif
}

// MARK: - Identifiable

extension PaymentMethodManagementViewState.Form: Identifiable {

    /// 表單的種類
    enum Kind: Hashable, Sendable {

        /// 新增付款方式
        case addition

        /// 編輯付款方式
        case editing
    }

    /// 以表單的種類為識別值；載入最新內容後原名稱可能改變，但仍是同一張表單
    var id: Kind {
        kind
    }
}

// MARK: - Computed Properties

extension PaymentMethodManagementViewState {

    /// 清單各列的名稱
    var names: [String] {
        paymentMethods.map(\.name)
    }

    /// 表單、刪除確認或通知其中一個正在呈現
    var isPresentingModal: Bool {
        form != nil || deletionCandidate != nil || notice != nil
    }

    #if DEBUG

    /// Preview 使用的固定內容，三個付款方式，其中兩個有分類
    static var sample: PaymentMethodManagementViewState {
        makeSample(
            paymentMethods: [
                PaymentMethodInfo(name: "信用卡", isCardless: false, isBankTransfer: false),
                PaymentMethodInfo(name: "無卡分期", isCardless: true, isBankTransfer: false),
                PaymentMethodInfo(name: "銀行匯款", isCardless: false, isBankTransfer: true),
            ]
        )
    }

    #endif
}

// MARK: - Internal Method

extension PaymentMethodManagementViewState {

    /// 清單一列顯示的分類
    ///
    /// - Parameter name: 付款方式名稱
    /// - Returns: 第一筆同名付款方式的分類，找不到時沒有分類
    func classification(for name: String) -> PaymentMethodFlags {
        guard let paymentMethod = paymentMethods.first(where: { $0.name == name }) else {
            return PaymentMethodFlags()
        }
        return PaymentMethodFlags(
            isCardless: paymentMethod.isCardless,
            isBankTransfer: paymentMethod.isBankTransfer
        )
    }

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
    ///   - paymentMethods: 清單顯示的付款方式與分類
    ///   - hasLoaded: 是否已經讀到主檔
    ///   - hasLoadFailed: 最近一次讀取是否失敗
    ///   - deletionCandidate: 正在確認刪除的付款方式名稱
    ///   - notice: 要告知使用者的失敗
    /// - Returns: 固定內容
    static func makeSample(
        form: Form? = nil,
        paymentMethods: [PaymentMethodInfo] = [],
        hasLoaded: Bool = true,
        hasLoadFailed: Bool = false,
        deletionCandidate: String? = nil,
        notice: LookupNotice? = nil
    ) -> PaymentMethodManagementViewState {
        PaymentMethodManagementViewState(
            form: form,
            paymentMethods: paymentMethods,
            hasLoaded: hasLoaded,
            hasLoadFailed: hasLoadFailed,
            deletionCandidate: deletionCandidate,
            notice: notice
        )
    }

    #endif
}
