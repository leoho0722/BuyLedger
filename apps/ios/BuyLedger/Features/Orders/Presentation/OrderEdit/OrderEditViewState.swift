//
//  OrderEditViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單編輯表單顯示的值，由共用模組的表單狀態對映；新增、編輯與合併確認共用
struct OrderEditViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 表單目前的階段
    var phase: Phase

    /// 是否會存成新的訂單；合併確認也算
    var isNewOrder: Bool

    /// 可以編輯之後的全部內容；還沒讀到時為 `nil`
    var editor: OrderEditEditor?

    /// 目前開啟的選擇器，一次只有一個；沒有時為 `nil`
    var presentedPicker: OrderEditPicker?

    /// 新增中的主檔選項；沒有時為 `nil`
    var addOption: OrderEditAddOption?

    /// 是否正在詢問要不要捨棄修改
    var isDiscardConfirmationPresented: Bool

    /// 沒有存成功的原因，等使用者確認；沒有時為 `nil`
    var problem: OrderEditProblem?

    /// 選擇器的選項是否沒有讀到，可以重試
    var isReferenceLoadFailed: Bool
}

// MARK: - Init

extension OrderEditViewState {

    /// 由共用模組的表單狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的表單狀態
    ///   - reader: 讀取以字串交出的數值
    ///   - photoOrderID: 已存檔的照片所屬的訂單編號，讀不到照片時用它要求補回
    @MainActor
    init(
        _ state: SharedPresentation.orderedit.OrderEditState,
        reader: SharedFieldReader,
        photoOrderID: String? = nil
    ) {
        let content = state.content
        self.init(
            phase: Phase(content.phase, reader: reader, photoOrderID: photoOrderID),
            isNewOrder: content.isNewOrder,
            editor: content.editor.map {
                OrderEditEditor($0, reader: reader, photoOrderID: photoOrderID)
            },
            presentedPicker: content.presentedPicker.map { OrderEditPicker($0) },
            addOption: content.addOption.map { OrderEditAddOption($0) },
            isDiscardConfirmationPresented: content.isDiscardConfirmationPresented,
            problem: content.problem.map { OrderEditProblem($0) },
            isReferenceLoadFailed: content.isReferenceLoadFailed
        )
    }
}

// MARK: - Nested Types

extension OrderEditViewState {

    /// 表單的階段
    enum Phase: Equatable, Sendable {

        /// 正在讀取訂單與主檔
        case loading

        /// 可以編輯
        case editing

        /// 正在儲存
        case saving

        /// 已儲存，等父層關閉
        case saved

        /// 已離開，等父層關閉
        case closed

        /// 要編輯的訂單已經不存在
        case missing

        /// 訂單讀取失敗，可以重試
        case loadFailed

        /// 訂單已在別處更新，這次沒有儲存
        ///
        /// - Parameter fields: 在別處改過的欄位；只有內容相同的更新時為空陣列
        case conflict(fields: [OrderEditConflictField])

        /// 儲存時訂單已經不存在，這次沒有儲存
        case deleted

        /// 合併的來源訂單已在別處更新，這次沒有儲存
        case sourcesChanged
    }

    /// 表單輸入欄的焦點識別值，依畫面由上而下排列
    enum FocusedField: Hashable, Sendable {

        /// 客戶名稱
        case customerName

        /// 客戶實付
        case chargedAmount

        /// 無卡折抵金額
        case cardlessDeduction

        /// 無卡補款金額
        case cardlessSupplement

        /// 商品成本
        case itemCost

        /// 外國國內運費
        case foreignDomesticShipping

        /// 國際運費
        case internationalShipping

        /// 國內運費
        case domesticShipping

        /// 指定費用的數值，手續費區與其他成本區共用
        ///
        /// - Parameter name: 費用名稱
        case feeValue(name: String)

        /// 指定商品的名稱
        ///
        /// - Parameter id: 商品明細的識別碼
        case itemName(id: String)

        /// 指定商品的單價
        ///
        /// - Parameter id: 商品明細的識別碼
        case itemUnitPrice(id: String)

        /// 備註
        case notes
    }
}

private extension OrderEditViewState.Phase {

    /// 由共用模組的階段建立
    ///
    /// - Parameters:
    ///   - phase: 共用模組的階段
    ///   - reader: 讀取以字串交出的數值
    ///   - photoOrderID: 已存檔的照片所屬的訂單編號
    @MainActor
    init(
        _ phase: any SharedPresentation.orderedit.OrderEditPhase,
        reader: SharedFieldReader,
        photoOrderID: String?
    ) {
        switch phase.sealedType() {
        case .loading:
            self = .loading

        case .editing:
            self = .editing

        case .saving:
            self = .saving

        case .saved:
            self = .saved

        case .closed:
            self = .closed

        case .missing:
            self = .missing

        case .loadFailed:
            self = .loadFailed

        case .conflict(let conflict):
            self = .conflict(
                fields: conflict.value.fields.map {
                    OrderEditConflictField($0, reader: reader, photoOrderID: photoOrderID)
                }
            )

        case .deleted:
            self = .deleted

        case .sourcesChanged:
            self = .sourcesChanged
        }
    }
}

// MARK: - Computed Properties

extension OrderEditViewState {

    /// 導覽標題
    var title: LocalizedStringResource {
        isNewOrder ? "orders.list.label.newOrder" : "orders.detail.label.editOrder"
    }

    /// 是否正在儲存或已經儲存，期間不能修改
    var isSaving: Bool {
        phase == .saving || phase == .saved
    }

    /// 是否不可以用下滑手勢關閉表單
    var isDismissDisabled: Bool {
        editor?.flags.isDismissalBlocked ?? false
    }

    /// 是否可以按下儲存；有讀不懂的數值時不可以
    var canSave: Bool {
        guard phase == .editing, let editor else {
            return false
        }
        return editor.flags.canSave && !editor.form.hasUnreadableNumber
    }

    /// 表單第一次可以編輯時要聚焦的輸入欄；只有還沒存過的訂單自動聚焦
    var initialFocus: FocusedField? {
        guard isNewOrder, phase == .editing, presentedPicker == nil else {
            return nil
        }
        return .customerName
    }

    /// 選項沒有新增成功時顯示給使用者的說明；沒有失敗時為 `nil`
    var addOptionFailureMessage: LocalizedStringResource? {
        guard let addOption, addOption.hasFailed else {
            return nil
        }
        return addOption.kind.additionFailureMessage
    }

    /// 這個畫面自己是否正在顯示對話框；推入的選擇器與照片不算
    var isPresentingModal: Bool {
        isDiscardConfirmationPresented || problem != nil || addOptionFailureMessage != nil
    }
}

extension OrderEditViewState.Phase {

    /// 是否顯示輸入欄與儲存鈕；讀取中先顯示停用的儲存鈕，讀完後工具列不會跳動
    var showsSaveButton: Bool {
        switch self {
        case .loading, .editing, .saving, .saved, .closed:
            true

        case .missing, .loadFailed, .conflict, .deleted, .sourcesChanged:
            false
        }
    }

    /// 是否顯示關閉鈕；衝突時由畫面上的兩個按鈕決定如何繼續
    var showsCloseButton: Bool {
        switch self {
        case .conflict:
            false

        case .loading, .editing, .saving, .saved, .closed, .missing, .loadFailed, .deleted,
                .sourcesChanged:
            true
        }
    }
}

extension OrderEditViewState.FocusedField {

    /// 是否使用沒有換行鍵的數字鍵盤
    var isNumeric: Bool {
        switch self {
        case .chargedAmount, .cardlessDeduction, .cardlessSupplement, .itemCost,
                .foreignDomesticShipping, .internationalShipping, .domesticShipping, .feeValue,
                .itemUnitPrice:
            true

        case .customerName, .itemName, .notes:
            false
        }
    }
}

// MARK: - Internal Method

extension OrderEditViewState {

    /// 畫面要顯示哪一個階段的內容
    ///
    /// - Parameter phaseBeforeClosing: 關閉之前顯示的階段；還沒關閉時為 `nil`
    /// - Returns: 目前的階段；關閉動畫期間維持關閉之前的階段，衝突或訊息畫面不會閃回表單
    func displayedPhase(beforeClosing phaseBeforeClosing: Phase?) -> Phase {
        guard phase == .closed, let phaseBeforeClosing else {
            return phase
        }
        return phaseBeforeClosing
    }

    /// 表單上目前推入的目的地
    ///
    /// - Parameter localRoute: 只有畫面知道的目的地：照片檢視器，或新增付款方式之後要留著的選擇器
    /// - Returns: 要顯示的目的地；沒有推入任何畫面時為 `nil`
    func visibleRoute(localRoute: OrderEditRoute?) -> OrderEditRoute? {
        guard phase == .editing else {
            return nil
        }
        return presentedPicker.map { .picker($0) } ?? localRoute
    }

    /// 內容改變後應該聚焦的輸入欄
    ///
    /// 新訂單第一次可以編輯時聚焦客戶名稱；開啟選擇器、離開編輯或輸入欄移除後清除焦點
    ///
    /// - Parameters:
    ///   - previous: 改變前的值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄；不該聚焦任何欄位時為 `nil`
    func resolvedFocus(from previous: Self, current: FocusedField?) -> FocusedField? {
        guard phase == .editing, presentedPicker == nil, let editor else {
            return nil
        }
        guard previous.phase != .loading else {
            return initialFocus
        }
        guard let current, editor.contains(current) else {
            return nil
        }
        return current
    }

    #if DEBUG

    /// 建立 Preview、畫面快照與測試使用的固定內容，沒有指定的欄位和剛開啟的新增表單相同
    ///
    /// - Parameters:
    ///   - phase: 表單的階段
    ///   - isNewOrder: 是否會存成新的訂單
    ///   - editor: 表單內容
    ///   - presentedPicker: 開啟的選擇器
    ///   - addOption: 新增中的主檔選項
    ///   - isDiscardConfirmationPresented: 是否正在詢問要不要捨棄修改
    ///   - problem: 沒有存成功的原因
    ///   - isReferenceLoadFailed: 選項是否沒有讀到
    /// - Returns: 固定的表單內容
    static func makeSample(
        phase: Phase = .editing,
        isNewOrder: Bool = true,
        editor: OrderEditEditor? = .sample,
        presentedPicker: OrderEditPicker? = nil,
        addOption: OrderEditAddOption? = nil,
        isDiscardConfirmationPresented: Bool = false,
        problem: OrderEditProblem? = nil,
        isReferenceLoadFailed: Bool = false
    ) -> Self {
        Self(
            phase: phase,
            isNewOrder: isNewOrder,
            editor: editor,
            presentedPicker: presentedPicker,
            addOption: addOption,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            problem: problem,
            isReferenceLoadFailed: isReferenceLoadFailed
        )
    }

    #endif
}

#if DEBUG

extension OrderEditViewState {

    /// Preview 使用的固定表單，新增訂單
    static var sample: Self {
        makeSample()
    }
}

#endif

extension OrderEditViewState.FocusedField {

    /// 建立這個數字欄位寫入新值時要送出的意圖
    ///
    /// - Parameter value: 使用者輸入的值
    /// - Returns: 帶有正規化十進位字串的意圖；不是數字欄位時為 `nil`
    func changeIntent(
        value: Decimal
    ) -> (any SharedPresentation.orderedit.OrderEditIntent)? {
        let text = CanonicalDecimal(value).text
        switch self {
        case .chargedAmount:
            return amountIntent(.CHARGED_AMOUNT, text: text)

        case .cardlessDeduction:
            return amountIntent(.CARDLESS_DEDUCTION, text: text)

        case .cardlessSupplement:
            return amountIntent(.CARDLESS_SUPPLEMENT, text: text)

        case .itemCost:
            return amountIntent(.ITEM_COST, text: text)

        case .foreignDomesticShipping:
            return amountIntent(.FOREIGN_DOMESTIC_SHIPPING, text: text)

        case .internationalShipping:
            return amountIntent(.INTERNATIONAL_SHIPPING, text: text)

        case .domesticShipping:
            return amountIntent(.DOMESTIC_SHIPPING, text: text)

        case .feeValue(let name):
            return SharedPresentation.orderedit.OrderEditIntent.FeeValueChanged(
                name: name,
                text: text
            )

        case .itemUnitPrice(let id):
            return SharedPresentation.orderedit.OrderEditIntent.ItemUnitPriceChanged(
                itemId: id,
                text: text
            )

        case .customerName, .itemName, .notes:
            return nil
        }
    }
}

// MARK: - Private Method

private extension OrderEditViewState.FocusedField {

    /// 建立寫入一個金額欄位的意圖
    ///
    /// - Parameters:
    ///   - field: 共用模組的金額欄位
    ///   - text: 正規化十進位字串
    /// - Returns: 寫入這個欄位的意圖
    func amountIntent(
        _ field: SharedPresentation.orderedit.OrderEditAmountField,
        text: String
    ) -> any SharedPresentation.orderedit.OrderEditIntent {
        SharedPresentation.orderedit.OrderEditIntent.AmountChanged(field: field, text: text)
    }
}
