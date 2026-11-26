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

        /// 合併來源訂單編號；非空代表這是「合併訂單」的確認草稿
        let mergeSourceIDs: [LedgerOrder.ID]

        /// 正規化後的選項與選擇器的推入路由
        var pickers: OrderEditPickersFeature.State

        /// 本次開啟表單的識別值，與訂單編號無關
        let id: UUID

        /// 表單開啟時的草稿，供判斷未儲存變更
        let initialDraft: OrderDraft

        /// 表單建立時的行事曆，供完整時間格式化使用
        let calendar: Calendar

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

        /// 刷卡手續費率的百分比繫結入口，畫面以百分比輸入，寫回時先捨入到兩位小數
        var cardFeeRatePercentage: Decimal {
            get {
                draft.cardFeeRate * 100
            }
            set {
                writeFeeRate(\.cardFeeRate, percentage: newValue)
            }
        }

        /// 平台手續費率的百分比繫結入口，畫面以百分比輸入，寫回時先捨入到兩位小數
        var platformFeeRatePercentage: Decimal {
            get {
                draft.platformFeeRate * 100
            }
            set {
                writeFeeRate(\.platformFeeRate, percentage: newValue)
            }
        }

        /// 金流手續費率的百分比繫結入口，畫面以百分比輸入，寫回時先捨入到兩位小數
        var paymentFeeRatePercentage: Decimal {
            get {
                draft.paymentFeeRate * 100
            }
            set {
                writeFeeRate(\.paymentFeeRate, percentage: newValue)
            }
        }

        /// 目前聚焦的欄位是否使用數字鍵盤
        var isNumericFieldFocused: Bool {
            switch focusedField {
            case .chargedAmount, .cardlessDeduction, .cardlessSupplement, .itemCost,
                    .foreignDomesticShipping, .internationalShipping, .domesticShipping,
                    .cardFeeRate, .platformFeeRate, .paymentFeeRate, .itemUnitPrice:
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

        /// 目前付款方式在主檔的分類旗標；空名稱或不在主檔時三個旗標皆關閉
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

        /// 是否必填齊全且無卡折抵未超過客戶實付
        var canSave: Bool {
            hasRequiredFields && !isCardlessDeductionExceeded
        }

        /// 是否顯示對帳狀態列
        var shouldShowReconciliationStatusRow: Bool {
            selectedPaymentMethodFlags.isCardless || selectedPaymentMethodFlags.isBankTransfer
        }

        /// 是否處於合併情境
        var isMergeContext: Bool {
            !mergeSourceIDs.isEmpty || !(original?.mergedSourceIDs.isEmpty ?? true)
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

        /// 依原始訂單與父層帶入的選項建立草稿狀態
        ///
        /// - Parameters:
        ///   - original: 要編輯的訂單；`nil` 表示新訂單
        ///   - id: 表單識別值
        ///   - options: 父層已建立的選項與注入行事曆
        ///   - currentDate: 新訂單的預設日期
        ///   - defaultCurrency: 新訂單的預設幣別；既有訂單與合併預填沿用原幣別
        ///   - prefill: 合併確認開啟時帶入的草稿、來源編號與保留照片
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
                defaultCurrency: defaultCurrency
            )
            self.draft = draft
            self.initialDraft = draft
            self.photos = OrderEditPhotosFeature.State(
                orderID: original?.id,
                draftPhotos: prefill?.keptPhotos ?? []
            )
            self.mergeSourceIDs = prefill?.mergeSourceIDs ?? []
            self.calendar = options.calendar
            self.pickers = OrderEditPickersFeature.State(options: options, draft: draft)
            self.id = id
        }

        /// 合併確認表單開啟時的初始資料
        struct Prefill: Equatable, Sendable {

            /// 合併後的表單草稿
            let draft: OrderDraft

            /// 合併來源訂單編號，主訂單在前
            let mergeSourceIDs: [LedgerOrder.ID]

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

            /// 刷卡手續費率
            case cardFeeRate

            /// 平台手續費率
            case platformFeeRate

            /// 金流手續費率
            case paymentFeeRate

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
        /// - Parameter request: 已成功寫入的主檔新增請求
        mutating func applyAddedOption(_ request: LookupAdditionRequest) {
            pickers.options.applyAddition(request)
            let name = request.addition.name
            switch request.kind {
            case .orderSource:
                draft.orderSource = name

            case .category:
                if isMergeContext {
                    if !draft.categories.contains(name) {
                        draft.categories.append(name)
                    }
                } else {
                    draft.categories = [name]
                }

            case .paymentMethod:
                draft.paymentMethod = name

            case .reconciliationStatus:
                draft.reconciliationStatus = name
            }
        }

        /// 將畫面輸入的百分比先四捨五入到兩位小數，再換算為費率寫回草稿；與目前費率相同時不寫回
        ///
        /// - Parameters:
        ///   - keyPath: 要寫回的草稿費率欄位
        ///   - percentage: 畫面輸入的百分比
        /// - Note: 正負數的中點皆向遠離零的方向捨入
        private mutating func writeFeeRate(
            _ keyPath: WritableKeyPath<OrderDraft, Decimal>,
            percentage: Decimal
        ) {
            var value = percentage
            var rounded = Decimal()
            NSDecimalRound(
                &rounded,
                &value,
                2,
                .plain
            )
            let rate = rounded / 100
            guard rate != draft[keyPath: keyPath] else {
                return
            }
            draft[keyPath: keyPath] = rate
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
            if state.original == nil, state.focusedField == nil {
                state.focusedField = .customerName
            }
            return .none

        case .addItemTapped:
            addItem(state: &state)
            return .none

        case .itemsDeleted(let offsets):
            state.draft.items.remove(atOffsets: offsets)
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
            state.draft.orderSource = name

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
            state.draft.paymentMethod = name

        case .reconciliationStatusSelected(let name):
            state.draft.reconciliationStatus = name

        case .currencySelected(let code):
            state.draft.currency = CurrencyCode(rawValue: code)

        case .addOptionRequested(let kind, let name, let flags):
            return .send(.delegate(.addOptionRequested(kind: kind, name: name, flags: flags)))
        }
        return .none
    }
}
