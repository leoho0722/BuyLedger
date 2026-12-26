//
//  OrderEditFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import ComposableArchitecture
import Foundation
import SwiftUI

/// 編輯或新增訂單表單的功能
@Reducer
struct OrderEditFeature {

    // MARK: - State

    /// 新增或編輯訂單時的草稿、焦點與子功能狀態
    @ObservableState
    struct State: Equatable, Identifiable, Sendable {

        /// 原始訂單；`nil` 代表「新訂單」流程
        let original: LedgerOrder?

        /// 表單草稿；只保留未儲存變更需要比較的欄位
        var draft: OrderDraft

        /// 照片草稿與編輯狀態；既有訂單的照片在區段出現時讀取
        var photos: OrderEditPhotosFeature.State

        /// 捨棄未儲存變更的確認彈窗
        @Presents var destination: Destination.State?

        /// 目前取得鍵盤焦點的欄位；`nil` 代表無焦點
        var focusedField: Field?

        /// 新訂單是否已套用開啟時的自動聚焦；從選擇器返回會再送一次 `.task`，不能再次搶走焦點
        var hasAppliedInitialFocus = false

        /// 計算合併草稿時的來源訂單，主訂單在前；非空代表這是「合併訂單」的確認草稿
        let mergeSources: [LedgerOrder]

        /// 正規化後的選項與選擇器的推入路由
        var pickers: OrderEditPickersFeature.State

        /// 本次開啟表單的識別值，與訂單編號無關
        let id: UUID

        /// 表單開啟時的草稿，供判斷未儲存變更
        let initialDraft: OrderDraft

        /// 表單建立時的行事曆，供完整時間格式化使用
        let calendar: Calendar

        /// 訂單來源變更清空付款方式後，是否要重新選擇付款方式才能存檔；從未選過付款方式的新訂單不受影響
        var shouldReselectPaymentMethod = false

        /// 依原始訂單是否存在提供標題的本地化資源
        var navigationTitleKey: LocalizedStringResource {
            original == nil ? "orders.list.label.newOrder" : "orders.detail.label.editOrder"
        }

        /// 客戶實付金額的繫結入口，只寫回實付欄位
        var chargedAmount: Decimal {
            get {
                draft.chargedAmount
            }
            set {
                draft.chargedAmount = newValue
            }
        }

        /// 無卡折抵金額的繫結入口，保留使用者輸入的金額
        var cardlessDeductionAmount: Decimal {
            get {
                draft.cardlessDeductionAmount
            }
            set {
                draft.cardlessDeductionAmount = newValue
            }
        }

        /// 目前聚焦的欄位是否使用數字鍵盤
        var isNumericFieldFocused: Bool {
            switch focusedField {
            case .chargedAmount, .cardlessDeduction, .cardlessSupplement, .itemCost,
                    .foreignDomesticShipping, .internationalShipping, .domesticShipping, .feeValue,
                    .itemUnitPrice:
                return true

            case .customerName, .itemName, .notes, nil:
                return false
            }
        }

        /// 顧客名稱、訂單來源與至少一個商品類別是否皆已填寫
        var hasRequiredFields: Bool {
            let fields = [draft.customerName, draft.orderSource]
            let hasCategory = draft.categories.contains {
                !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            return hasCategory && fields.allSatisfy {
                !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
        }

        /// 草稿或照片是否有未儲存變更
        var isDirty: Bool {
            draft != initialDraft || photos.hasEditedPhotos
        }

        /// 目前付款方式在主檔的分類旗標；空名稱或不在主檔時兩個旗標皆關閉
        var selectedPaymentMethodFlags: PaymentMethodFlags {
            let trimmed = draft.paymentMethod.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                return .none
            }
            let paymentMethod = pickers.options.paymentMethods.first { $0.name == trimmed }
            return paymentMethod?.currentFlags ?? .none
        }

        /// 是否為無卡付款且折抵超過客戶實付
        var isCardlessDeductionExceeded: Bool {
            selectedPaymentMethodFlags.isCardless
                && draft.cardlessDeductionAmount > max(0, draft.chargedAmount)
        }

        /// 是否必填齊全、無卡折抵未超過客戶實付，且不需要重新選擇付款方式
        var canSave: Bool {
            hasRequiredFields && !isCardlessDeductionExceeded && !shouldReselectPaymentMethod
        }

        /// 是否顯示對帳狀態列
        var shouldShowReconciliationStatusRow: Bool {
            selectedPaymentMethodFlags.isCardless || selectedPaymentMethodFlags.isBankTransfer
        }

        /// 合併來源訂單編號，主訂單在前
        var mergeSourceIDs: [LedgerOrder.ID] {
            mergeSources.map(\.id)
        }

        /// 是否處於合併情境
        var isMergeContext: Bool {
            !mergeSources.isEmpty || !(original?.mergedSourceIDs.isEmpty ?? true)
        }

        /// 表單可選的訂單狀態；草稿為合併狀態時才包含該選項
        var availableStatuses: [OrderStatus] {
            OrderStatusRules.selectableStatuses(for: draft.status)
        }

        /// 開團選擇列的呈現資料；未選時為未歸團，已選時帶以頓號串接的原開團名稱
        var campaignsDisplayText: CampaignsDisplayText {
            draft.campaignNames.isEmpty
                ? .unassigned
                : .names(draft.campaignNames.formatted(.ideographicCommaList(omitsBlank: false)))
        }

        /// 手續費區的費用，來源是訂單來源或付款方式，維持清單內的順序
        var feeSectionEntries: [OrderFeeEntry] {
            draft.feeEntries.filter { $0.origin == .orderSource || $0.origin == .paymentMethod }
        }

        /// 其他成本區的費用，來源是其他，維持清單內的順序
        var otherCostEntries: [OrderFeeEntry] {
            draft.feeEntries.filter { $0.origin == .other }
        }

        /// 手續費區是否顯示百分比輸入說明，至少有一筆比例費用才顯示
        var shouldShowFeeSectionRateNotice: Bool {
            containsRateEntry(in: feeSectionEntries)
        }

        /// 其他成本區是否顯示百分比輸入說明，至少有一筆比例費用才顯示
        var shouldShowOtherCostsRateNotice: Bool {
            containsRateEntry(in: otherCostEntries)
        }

        /// 其他成本區可從主檔加入的費用項目名稱，已在清單內的不列，依名稱排序
        var addableFeeItemNames: [String] {
            OrderFeeEntryResolver
                .addableFeeItems(feeItems: pickers.options.feeItems, entries: draft.feeEntries)
                .map(\.name)
        }

        /// 付款方式是否可以選擇；要先選訂單來源，選擇器才列得出該來源接受的付款方式
        var isPaymentMethodSelectable: Bool {
            !draft.orderSource.isEmpty
        }

        /// 付款方式選擇器的選項，只列目前訂單來源接受的付款方式並依名稱排序；尚未選訂單來源或來源不在主檔時為空
        var paymentMethodOptions: [String] {
            OrderFeeEntryResolver.acceptedPaymentMethodNames(
                of: draft.orderSource,
                orderSources: pickers.options.orderSourceInfos
            )
        }

        /// 依原始訂單與父層帶入的選項建立草稿狀態
        ///
        /// - Parameters:
        ///   - original: 要編輯的訂單；`nil` 表示新訂單
        ///   - id: 表單識別值
        ///   - options: 父層已建立的選項與注入行事曆
        ///   - currentDate: 新訂單的預設日期
        ///   - defaultCurrency: 新訂單的預設幣別；既有訂單與合併預填沿用原幣別
        ///   - prefill: 合併確認開啟時帶入的草稿、來源訂單與保留照片
        init(
            original: LedgerOrder? = nil,
            id: UUID,
            options: OrderEditOptions = .empty,
            currentDate: Date,
            defaultCurrency: CurrencyCode = .twd,
            prefill: Prefill? = nil
        ) {
            self.original = original
            let draft = prefill?.draft ?? OrderDraft(
                original: original,
                currentDate: currentDate,
                defaultCurrency: defaultCurrency,
                feeItems: options.feeItems
            )
            self.draft = draft
            self.initialDraft = draft
            self.photos = OrderEditPhotosFeature.State(
                orderID: original?.id,
                draftPhotos: prefill?.keptPhotos ?? []
            )
            self.mergeSources = prefill?.mergeSources ?? []
            self.calendar = options.calendar
            self.pickers = OrderEditPickersFeature.State(options: options, draft: draft)
            self.id = id
        }

        /// 合併確認表單開啟時的初始資料
        struct Prefill: Equatable, Sendable {

            /// 合併後的表單草稿
            let draft: OrderDraft

            /// 計算草稿時的來源訂單，主訂單在前
            let mergeSources: [LedgerOrder]

            /// 使用者選擇保留的照片
            let keptPhotos: [Data]
        }

        /// 開團選擇列的呈現資料，區分走本地化的未歸團與維持原文的開團名稱
        enum CampaignsDisplayText: Equatable, Sendable {

            /// 尚未歸屬任何開團，由畫面以本地化鍵顯示
            case unassigned

            /// 已選開團名稱，屬使用者資料，畫面以 verbatim 顯示
            ///
            /// - Parameter string: 以頓號串接的開團名稱
            case names(String)
        }

        /// 表單中可取得鍵盤焦點的欄位
        enum Field: Hashable {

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
            case itemName(LedgerOrderItem.ID)

            /// 指定商品的單價
            ///
            /// - Parameter id: 商品明細的識別碼
            case itemUnitPrice(LedgerOrderItem.ID)

            /// 備註
            case notes
        }

        /// 建立含商品數量的本地化資源
        ///
        /// - Parameter quantity: 商品數量
        /// - Returns: 含數量參數的本地化資源
        func itemQuantityDisplayText(_ quantity: Int) -> LocalizedStringResource {
            LocalizedStringResource("orders.detail.label.quantity", defaultValue: "\(quantity)")
        }

        /// 建立含草稿幣別的商品明細標題 resource
        ///
        /// - Returns: 含幣別代碼參數的本地化資源
        func itemDetailsTitle() -> LocalizedStringResource {
            LocalizedStringResource(
                "orders.edit.label.itemDetailsCurrency",
                defaultValue: "\(draft.currency.rawValue)"
            )
        }

        /// 依注入的行事曆與目前語言組成完整訂購日期說明
        ///
        /// - Parameter locale: 畫面目前套用的語言與地區
        /// - Returns: 含完整時間戳參數的本地化資源
        func orderDateTimestampText(locale: Locale) -> LocalizedStringResource {
            let timestamp = draft.date.formatted(
                .fullTimestamp(timeZone: calendar.timeZone, locale: locale)
            )
            return LocalizedStringResource(
                "orders.edit.label.orderDateTimestamp",
                defaultValue: "\(timestamp)"
            )
        }

        /// 提供手續費輸入說明 resource，數字依 App 語言格式化
        ///
        /// - Parameter locale: App 選定、用於數字呈現的 `locale`
        /// - Returns: 帶有格式化數字參數的手續費輸入說明 resource
        func feeRateInputMessage(locale: Locale) -> LocalizedStringResource {
            let exampleValue = 1.5.formatted(
                .number.precision(.fractionLength(0...1)).locale(locale)
            )
            let examplePercent = 0.015.formatted(.percentUpToOneFractionDigit(locale: locale))
            let minimumPercent = 0.0.formatted(.percentUpToOneFractionDigit(locale: locale))
            let maximumPercent = 1.0.formatted(.percentUpToOneFractionDigit(locale: locale))

            return LocalizedStringResource(
                "orders.edit.message.feeRateInputNotice",
                defaultValue: "\(exampleValue)\(examplePercent)\(minimumPercent)\(maximumPercent)"
            )
        }

        /// 將已落盤的主檔項目加入清單並選取
        ///
        /// - Parameters:
        ///   - request: 已成功寫入的主檔新增請求
        ///   - catalog: 寫入成功後的主檔目錄，付款方式與旗標、訂單來源設定、費用項目整份改用它
        /// - Note: 新增付款方式時，草稿的訂單來源已不是送出請求時的來源就只更新選項、不選取
        mutating func applyAddedOption(_ request: LookupAdditionRequest, catalog: LookupCatalog) {
            pickers.replaceCatalogDerivedOptions(from: catalog, draft: draft)
            pickers.options.applyAddition(request)
            let name = request.addition.name
            switch request.kind {
            case .orderSource:
                selectOrderSource(name)

            case .category:
                if isMergeContext {
                    if !draft.categories.contains(name) {
                        draft.categories.append(name)
                    }
                } else {
                    draft.categories = [name]
                }

            case .paymentMethod:
                // 寫入期間訂單來源改過時只更新選項，選取會繞過換來源後要重選付款方式的存檔限制
                let currentOrderSource = draft.orderSource.trimmingCharacters(
                    in: .whitespacesAndNewlines
                )
                if (request.orderSourceName ?? "") == currentOrderSource {
                    selectPaymentMethod(name)
                }

            case .reconciliationStatus:
                draft.reconciliationStatus = name
            }
        }

        /// 選定訂單來源：換掉來源帶入的費用，原付款方式不被新來源接受時清空並要求重新選擇
        ///
        /// - Parameter name: 選定的訂單來源名稱
        /// - Note: 原付款方式仍被新來源接受時保留，並換成新組合的費用；不接受時一併移除付款方式帶入的費用
        mutating func selectOrderSource(_ name: String) {
            let resolution = OrderFeeEntryResolver.selectingOrderSource(
                name,
                entries: draft.feeEntries,
                paymentMethod: draft.paymentMethod,
                feeItems: pickers.options.feeItems,
                orderSources: pickers.options.orderSourceInfos
            )
            if !draft.paymentMethod.isEmpty, resolution.paymentMethod.isEmpty {
                shouldReselectPaymentMethod = true
            }
            draft.orderSource = name
            draft.paymentMethod = resolution.paymentMethod
            draft.feeEntries = resolution.entries
        }

        /// 選定付款方式：換成目前訂單來源與該付款方式組合的費用，並解除重新選擇的要求
        ///
        /// - Parameter name: 選定的付款方式名稱
        mutating func selectPaymentMethod(_ name: String) {
            draft.feeEntries = OrderFeeEntryResolver.selectingPaymentMethod(
                name,
                entries: draft.feeEntries,
                orderSource: draft.orderSource,
                feeItems: pickers.options.feeItems,
                orderSources: pickers.options.orderSourceInfos
            )
            draft.paymentMethod = name
            shouldReselectPaymentMethod = false
        }

        /// 費用數值欄顯示的數值，以名稱定位；比例費用是百分比，固定金額是新台幣金額
        ///
        /// - Parameter name: 費用名稱
        /// - Returns: 該筆費用的 `inputValue`，清單內找不到時為零
        /// - Note: 數值欄寫入後會立即讀回，畫面的繫結必須經這裡讀目前狀態，不能讀畫面建立時的費用副本
        func feeInputValue(named name: String) -> Decimal {
            guard let entry = draft.feeEntries.first(where: { $0.name == name }) else {
                return 0
            }
            return entry.inputValue
        }

        /// 改變某筆費用的數值，以名稱定位，寫入規則交給 `OrderFeeEntry.replacingInputValue(_:)`
        ///
        /// - Parameters:
        ///   - name: 費用名稱，清單內找不到時不處理
        ///   - value: 新數值；比例費用傳百分比 (4.56 代表 4.56%)，固定金額傳新台幣金額
        /// - Note: 範圍夾限在存檔時處理，與寫入前後數值相同時不改動草稿
        mutating func changeFeeValue(named name: String, to value: Decimal) {
            guard let index = draft.feeEntries.firstIndex(where: { $0.name == name }) else {
                return
            }
            let entry = draft.feeEntries[index]
            let writtenEntry = entry.replacingInputValue(value)
            guard writtenEntry != entry else {
                return
            }
            draft.feeEntries[index] = writtenEntry
        }

        /// 加入主檔中尚未在費用清單的費用項目，數值取預設值、來源為其他
        ///
        /// - Parameter name: 要加入的費用項目名稱，已在清單或主檔找不到時不處理
        mutating func addFeeItem(named name: String) {
            draft.feeEntries = OrderFeeEntryResolver.addingFeeItem(
                named: name,
                to: draft.feeEntries,
                feeItems: pickers.options.feeItems
            )
        }

        /// 移除指定名稱的費用，正在編輯該費用的數值欄時一併清除焦點
        ///
        /// - Parameter name: 要移除的費用名稱
        mutating func removeFee(named name: String) {
            draft.feeEntries.removeAll { $0.name == name }
            if focusedField == .feeValue(name: name) {
                focusedField = nil
            }
        }

        /// 判斷費用清單是否至少有一筆比例費用
        ///
        /// - Parameter entries: 要檢查的費用清單
        /// - Returns: 清單內有比例費用時為 `true`
        private func containsRateEntry(in entries: [OrderFeeEntry]) -> Bool {
            entries.contains { $0.calculation == .rate }
        }
    }

    // MARK: - Action

    /// 表單可處理的事件
    enum Action: BindableAction {

        /// `SwiftUI` 雙向繫結事件
        ///
        /// - Parameter action: 被修改的繫結欄位與新值
        case binding(BindingAction<State>)

        /// 使用者在表單上的操作
        ///
        /// - Parameter action: 畫面送出的表單事件
        case view(View)

        /// 交給父層處理的表單請求
        ///
        /// - Parameter action: 通過驗證後交給父層的請求
        case delegate(Delegate)

        /// 捨棄確認的呈現與按鈕事件
        ///
        /// - Parameter action: Destination 的呈現或操作事件
        case destination(PresentationAction<Destination.Action>)

        /// 照片區段送出的事件與載入結果
        ///
        /// - Parameter action: 照片子功能要處理的事件
        case photos(OrderEditPhotosFeature.Action)

        /// 選項選擇器的繫結、畫面操作與選取請求
        ///
        /// - Parameter action: 選項子功能要處理的事件
        case pickers(OrderEditPickersFeature.Action)

        /// 使用者在表單上的操作
        @CasePathable
        enum View: Equatable {

            /// 日期選擇器寫回新日期
            ///
            /// - Parameter date: 選擇器寫回的日期
            case dateComponentsChanged(Date)

            /// 使用者按下取消
            case cancelTapped

            /// 使用者按下儲存
            case saveTapped

            /// 表單出現時，新訂單自動聚焦第一個欄位
            case task

            /// 使用者點擊「新增商品」，附加一筆空白商品明細
            case addItemTapped

            /// 使用者滑動刪除指定位置的商品明細
            ///
            /// - Parameter offsets: 要刪除的商品明細位置
            case itemsDeleted(IndexSet)

            /// 使用者改了某筆費用的數值
            ///
            /// - Parameters:
            ///   - name: 費用名稱
            ///   - value: 新數值；比例費用是百分比，固定金額是新台幣金額
            case feeValueChanged(name: String, value: Decimal)

            /// 使用者滑動刪除某筆費用
            ///
            /// - Parameter name: 要刪除的費用名稱
            case feeDeleted(String)
        }

        /// 交給父層處理的表單請求
        @CasePathable
        enum Delegate: Equatable {

            /// 必填完整，請父層儲存目前的草稿
            case saveRequested

            /// 請父層先寫入主檔，成功後才加入清單與選取
            ///
            /// - Parameters:
            ///   - kind: 要新增的主檔種類
            ///   - name: 已去除前後空白的名稱
            ///   - flags: 付款方式分類旗標；其他主檔使用 `.none`
            case addOptionRequested(kind: LookupKind, name: String, flags: PaymentMethodFlags)
        }
    }

    // MARK: - Dependencies

    /// 關閉目前呈現的表單
    @Dependency(\.dismiss) private var dismiss

    /// 日期選擇器改選分鐘時補入的現在時間，測試可注入固定值
    @Dependency(\.date) private var date

    /// 產生新商品明細的識別碼，測試可注入固定值
    @Dependency(\.uuid) private var uuid

    // MARK: - Body

    /// 組合草稿繫結、照片、選項選擇與表單事件處理
    var body: some ReducerOf<Self> {
        BindingReducer()

        Scope(state: \.photos, action: \.photos) {
            OrderEditPhotosFeature()
        }

        Scope(state: \.pickers, action: \.pickers) {
            OrderEditPickersFeature()
        }

        Reduce(core)
            .ifLet(\.$destination, action: \.destination)
    }
}

// MARK: - Nested Types

extension OrderEditFeature {

    /// 訂單編輯表單可呈現的確認或提示
    @Reducer
    enum Destination {

        /// 顯示確認或提示的 alert
        ///
        /// - Parameter alert: 要呈現的標題、訊息與按鈕
        @ReducerCaseIgnored case alert(AlertState<Alert>)

        /// Destination 可接收的 alert 事件
        @CasePathable
        enum Action {

            /// alert 的按鈕事件
            ///
            /// - Parameter action: 使用者選取的選項
            case alert(Alert)
        }

        /// 捨棄確認彈窗的選項
        @CasePathable
        enum Alert: Equatable {

            /// 使用者確認捨棄未儲存的變更並關閉表單
            case discard
        }
    }
}

// MARK: - Internal Method

extension OrderEditFeature.Destination.State {

    /// 建立訂單編輯表單的捨棄確認
    ///
    /// - Returns: 包含確認內容的 Destination state
    static func discardConfirmation() -> Self {
        .alert(
            AlertState {
                TextState("orders.list.label.discardChanges")
            } actions: {
                ButtonState(role: .destructive, action: .discard) {
                    TextState("orders.list.label.discardChanges")
                }
                ButtonState(role: .cancel) {
                    TextState("orders.list.label.keepEditing")
                }
            } message: {
                TextState("orders.edit.message.orderHasUnsaved")
            }
        )
    }
}

// MARK: - Equatable

extension OrderEditFeature.Destination.State: Equatable {}

// MARK: - Private Method

private extension OrderEditFeature {

    /// 更新表單草稿，並套用子功能的選取或新增選項請求
    ///
    /// - Parameters:
    ///   - state: 要更新的父層表單狀態
    ///   - action: 父層或子功能送出的事件
    /// - Returns: 存檔、主檔新增或關閉表單的效果
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .binding:
            return .none

        case .view(let view):
            return apply(view, state: &state)

        case .delegate:
            return .none

        case .destination(.presented(.alert(.discard))):
            state.focusedField = nil
            return .run { _ in await dismiss() }

        case .destination:
            return .none

        case .photos(.delegate(let delegate)):
            switch delegate {
            case .photoViewerRequested(let index):
                state.pickers.pickerRoute = .photoViewer(index: index)
            }
            return .none

        case .photos:
            return .none

        case .pickers(.delegate(let selection)):
            return applyPickerSelection(selection, state: &state)

        case .pickers:
            return .none
        }
    }

    /// 依表單事件更新草稿或回傳對應效果
    ///
    /// - Parameters:
    ///   - action: 草稿編輯畫面送出的事件
    ///   - state: 要套用操作的表單狀態
    /// - Returns: 存檔、取消或關閉效果；同步編輯不產生效果
    func apply(_ action: Action.View, state: inout State) -> Effect<Action> {
        switch action {
        case .dateComponentsChanged(let value):
            updateDate(value, state: &state)
            return .none

        case .cancelTapped:
            return cancel(state: &state)

        case .saveTapped:
            return save(state: &state)

        case .task:
            if state.original == nil, !state.hasAppliedInitialFocus {
                state.hasAppliedInitialFocus = true
                state.focusedField = state.focusedField ?? .customerName
            }
            return .none

        case .addItemTapped:
            addItem(state: &state)
            return .none

        case .itemsDeleted(let offsets):
            state.draft.items.remove(atOffsets: offsets)
            return .none

        case .feeValueChanged(let name, let value):
            state.changeFeeValue(named: name, to: value)
            return .none

        case .feeDeleted(let name):
            state.removeFee(named: name)
            return .none
        }
    }

    /// 更新日期選擇結果，重選同分鐘或初始分鐘時保留原本秒數
    ///
    /// - Parameters:
    ///   - newValue: 日期選擇器送出的值
    ///   - state: 要更新日期的表單狀態
    func updateDate(_ newValue: Date, state: inout State) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        var components = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: newValue
        )
        let initialComponents = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: state.initialDraft.date
        )
        if components == initialComponents {
            state.draft.date = state.initialDraft.date
            return
        }
        let draftComponents = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: state.draft.date
        )
        guard components != draftComponents else {
            return
        }
        components.second = calendar.component(.second, from: date.now)
        state.draft.date = calendar.date(from: components) ?? newValue
    }

    /// 取消編輯，草稿有變更時先呈現捨棄確認
    ///
    /// - Parameter state: 要判斷修改狀態並清除焦點的表單狀態
    /// - Returns: 關閉表單的效果；有未儲存變更時只更新彈窗
    func cancel(state: inout State) -> Effect<Action> {
        if state.isDirty {
            state.destination = .discardConfirmation()
            return .none
        }
        state.focusedField = nil
        return .run { _ in await dismiss() }
    }

    /// 必填完整時先請父層儲存，再關閉表單
    ///
    /// - Parameter state: 要驗證並清除焦點的表單狀態
    /// - Returns: 存檔請求與關閉效果；必填未齊時不產生效果
    func save(state: inout State) -> Effect<Action> {
        guard state.canSave else {
            return .none
        }
        state.focusedField = nil
        return .run { send in
            await send(.delegate(.saveRequested))
            await dismiss()
        }
    }

    /// 以注入的識別碼新增空白商品明細
    ///
    /// - Parameter state: 要加入商品明細的表單狀態
    func addItem(state: inout State) {
        state.draft.items.append(
            LedgerOrderItem(
                id: uuid(),
                name: "",
                quantity: 1,
                unitPrice: 0
            )
        )
    }

    /// 將子層選取請求套用到父層持有的草稿
    ///
    /// - Parameters:
    ///   - selection: 子層回報的選取或新增選項
    ///   - state: 唯一持有訂單草稿的父層狀態
    /// - Returns: 新增選項時轉送父層原有的主檔請求；其他選取不產生效果
    func applyPickerSelection(
        _ selection: OrderEditPickersFeature.Action.Delegate,
        state: inout State
    ) -> Effect<Action> {
        switch selection {
        case .orderSourceSelected(let name):
            // 選到目前已選的訂單來源不算變更，保留既有的付款方式與費用
            if name != state.draft.orderSource {
                state.selectOrderSource(name)
            }

        case .categorySelected(let name):
            state.draft.categories = [name]

        case .categoryToggled(let name):
            if let index = state.draft.categories.firstIndex(of: name) {
                state.draft.categories.remove(at: index)
            } else {
                state.draft.categories.append(name)
            }

        case .campaignSelected(let name):
            state.draft.campaignNames = name.isEmpty ? [] : [name]

        case .campaignToggled(let name):
            if let index = state.draft.campaignNames.firstIndex(of: name) {
                state.draft.campaignNames.remove(at: index)
            } else {
                state.draft.campaignNames.append(name)
            }

        case .paymentMethodSelected(let name):
            // 選到目前已選的付款方式不算變更，保留既有的費用
            if name != state.draft.paymentMethod {
                state.selectPaymentMethod(name)
            }

        case .reconciliationStatusSelected(let name):
            state.draft.reconciliationStatus = name

        case .currencySelected(let code):
            state.draft.currency = CurrencyCode(rawValue: code)

        case .feeItemSelected(let name):
            state.addFeeItem(named: name)

        case .addOptionRequested(let kind, let name, let flags):
            return .send(.delegate(.addOptionRequested(kind: kind, name: name, flags: flags)))
        }
        return .none
    }
}
