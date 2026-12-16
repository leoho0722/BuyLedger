//
//  OrderEditPickersFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation

/// 管理訂單編輯的選項清單與選擇器路由，草稿選取交由父層套用
@Reducer
struct OrderEditPickersFeature {

    // MARK: - State

    /// 選項選擇器的清單與目前推入的路由
    @ObservableState
    struct State: Equatable, Sendable {

        /// 已補齊草稿使用值並完成去重與排序的選項
        var options: OrderEditOptions

        /// 目前推入的選擇器或照片檢視器；`nil` 代表未開啟
        var pickerRoute: PickerRoute?

        /// 以開啟表單時的草稿快照補齊選項清單
        ///
        /// - Parameters:
        ///   - options: 父層注入的選項清單
        ///   - draft: 只供初始化整理使用的草稿快照
        init(options: OrderEditOptions = .empty, draft: OrderDraft) {
            self.options = Self.normalized(options: options, draft: draft)
        }

        /// 訂單編輯表單內可推入的選擇器與照片檢視器
        enum PickerRoute: Hashable {

            /// 訂單來源選擇器
            case orderSource

            /// 商品類別選擇器
            case category

            /// 開團選擇器 (合併情境多選)
            case campaign

            /// 付款方式選擇器
            case paymentMethod

            /// 對帳狀態選擇器
            case reconciliationStatus

            /// 幣別選擇器
            case currency

            /// 費用項目選擇器，其他成本區用來加入尚未在清單內的費用
            case feeItem

            /// 照片檢視器，以推入方式呈現，避免重疊兩層表單
            ///
            /// - Parameter index: 要檢視的照片位置
            case photoViewer(index: Int)
        }

        /// 以主檔目錄整份替換由主檔衍生的選項 (付款方式與旗標、訂單來源設定、費用項目)，再補入草稿已使用而主檔沒有的值
        ///
        /// - Parameters:
        ///   - catalog: 主檔新增成功後容器讀到的主檔目錄
        ///   - draft: 目前的表單草稿，只供補入已使用的值
        mutating func replaceCatalogDerivedOptions(from catalog: LookupCatalog, draft: OrderDraft) {
            var replaced = options
            replaced.paymentMethods = catalog.paymentMethods
            replaced.orderSourceInfos = catalog.orderSourceInfos
            replaced.feeItems = catalog.feeItems
            options = Self.normalized(options: replaced, draft: draft)
        }

        /// 整理父層注入的清單，並補入草稿已使用的值
        ///
        /// - Parameters:
        ///   - options: 父層提供的選項與行事曆
        ///   - draft: 開啟表單時的草稿快照，不由此型別持有
        /// - Returns: 去重、補齊並排序後的選項
        private static func normalized(
            options: OrderEditOptions,
            draft: OrderDraft
        ) -> OrderEditOptions {
            var orderSources = Set(options.orderSources)
            let orderSource = draft.orderSource.trimmingCharacters(in: .whitespacesAndNewlines)
            if !orderSource.isEmpty {
                orderSources.insert(orderSource)
            }
            let normalizedOrderSources = orderSources.sorted { lhs, rhs in
                lhs.localizedStandardCompare(rhs) == .orderedAscending
            }

            var categories = Set(options.categories)
            let draftCategories = draft.categories.map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            categories.formUnion(draftCategories.filter { !$0.isEmpty })
            let normalizedCategories = categories.sorted { lhs, rhs in
                lhs.localizedStandardCompare(rhs) == .orderedAscending
            }

            var paymentMethods: [String: PaymentMethodInfo] = [:]
            for info in options.paymentMethods {
                paymentMethods[info.name] = info
            }
            let paymentMethod = draft.paymentMethod.trimmingCharacters(in: .whitespacesAndNewlines)
            if !paymentMethod.isEmpty, paymentMethods[paymentMethod] == nil {
                paymentMethods[paymentMethod] = PaymentMethodInfo.withoutFlags(name: paymentMethod)
            }
            let normalizedPaymentMethods = paymentMethods.values.sorted { lhs, rhs in
                lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }

            var reconciliationStatuses = Set(options.reconciliationStatuses)
            let reconciliationStatus = draft.reconciliationStatus
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !reconciliationStatus.isEmpty {
                reconciliationStatuses.insert(reconciliationStatus)
            }
            let normalizedReconciliationStatuses = reconciliationStatuses.sorted { lhs, rhs in
                lhs.localizedStandardCompare(rhs) == .orderedAscending
            }

            var campaigns = Set(options.campaigns)
            let draftCampaigns = draft.campaignNames.map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            campaigns.formUnion(draftCampaigns.filter { !$0.isEmpty })
            let normalizedCampaigns = campaigns.sorted { lhs, rhs in
                lhs.localizedStandardCompare(rhs) == .orderedAscending
            }

            let currencyCodes = options.currencyCodes.isEmpty
                ? CurrencyCode.defaults : options.currencyCodes
            var currencies = Set(currencyCodes)
            currencies.insert(draft.currency)
            let normalizedCurrencies = currencies.sorted { lhs, rhs in
                lhs.rawValue.localizedStandardCompare(rhs.rawValue) == .orderedAscending
            }

            // 從傳入的選項複製，沒有整理的欄位 (費用項目、訂單來源設定、行事曆) 原樣保留
            var normalizedOptions = options
            normalizedOptions.orderSources = normalizedOrderSources
            normalizedOptions.categories = normalizedCategories
            normalizedOptions.paymentMethods = normalizedPaymentMethods
            normalizedOptions.reconciliationStatuses = normalizedReconciliationStatuses
            normalizedOptions.campaigns = normalizedCampaigns
            normalizedOptions.currencyCodes = normalizedCurrencies
            return normalizedOptions
        }
    }

    // MARK: - Action

    /// 選擇器的繫結、畫面操作與交給父層的選取請求
    enum Action: BindableAction, Equatable {

        /// 選擇器路由的雙向繫結事件
        ///
        /// - Parameter action: 被修改的欄位與新值
        case binding(BindingAction<State>)

        /// 使用者在選擇器上的操作
        ///
        /// - Parameter action: 畫面送出的選項事件
        case view(View)

        /// 交給父層寫入草稿或新增主檔的請求
        ///
        /// - Parameter action: 父層需要套用的選取結果
        case delegate(Delegate)

        /// 使用者開啟選擇器、選取或新增選項
        @CasePathable
        enum View: Equatable {

            /// 使用者透過「新增來源」彈窗確認新增一筆訂單來源名稱
            ///
            /// - Parameter name: 尚未去除前後空白的來源名稱
            case addOrderSourceTapped(String)

            /// 使用者透過「新增類別」彈窗確認新增一筆類別名稱
            ///
            /// - Parameter name: 尚未去除前後空白的類別名稱
            case addCategoryTapped(String)

            /// 單選模式下選擇一個商品類別 (覆寫為單元素陣列)
            ///
            /// - Parameter name: 被選擇的類別名稱
            case categorySelected(String)

            /// 合併情境下切換一個商品類別的選取狀態
            ///
            /// - Parameter name: 被切換的類別名稱
            case categoryToggled(String)

            /// 單選模式下選擇一個開團；空字串代表未歸團
            ///
            /// - Parameter name: 被選擇的開團名稱
            case campaignSelected(String)

            /// 合併情境下切換一個開團的選取狀態
            ///
            /// - Parameter name: 被切換的開團名稱
            case campaignToggled(String)

            /// 確認新增付款方式及其旗標
            ///
            /// - Parameters:
            ///   - name: 尚未去除前後空白的付款方式名稱
            ///   - flags: 付款方式的分類旗標
            case addPaymentMethodTapped(name: String, flags: PaymentMethodFlags)

            /// 使用者透過「新增對帳狀態」彈窗確認新增一筆對帳狀態名稱
            ///
            /// - Parameter name: 尚未去除前後空白的對帳狀態名稱
            case addReconciliationStatusTapped(String)

            /// 使用者點擊「訂單來源」列，開啟來源選擇頁
            case orderSourcePickerTapped

            /// 使用者點擊「商品類別」列，開啟類別選擇頁
            case categoryPickerTapped

            /// 使用者點擊「開團」列 (合併情境)，開啟開團多選頁
            case campaignPickerTapped

            /// 使用者點擊「幣別」列，開啟幣別選擇頁
            case currencyPickerTapped

            /// 使用者點擊「付款方式」列，開啟付款方式選擇頁
            case paymentMethodPickerTapped

            /// 使用者點擊「對帳狀態」列，開啟對帳狀態選擇頁
            case reconciliationStatusPickerTapped

            /// 使用者點擊其他成本區的「新增費用」，開啟費用項目選擇頁
            case feeItemPickerTapped

            /// 使用者在來源選擇頁選定訂單來源
            ///
            /// - Parameter source: 被選定的訂單來源名稱
            case orderSourceSelected(String)

            /// 使用者在付款方式選擇頁選定付款方式
            ///
            /// - Parameter method: 被選定的付款方式名稱
            case paymentMethodSelected(String)

            /// 使用者在對帳狀態選擇頁選定對帳狀態
            ///
            /// - Parameter status: 被選定的對帳狀態名稱
            case reconciliationStatusSelected(String)

            /// 使用者在幣別選擇頁選定幣別 (以 ISO 4217 代碼傳入)
            ///
            /// - Parameter code: 被選定的幣別代碼
            case currencySelected(String)

            /// 使用者在費用項目選擇頁選定要加入的費用項目
            ///
            /// - Parameter name: 被選定的費用項目名稱
            case feeItemSelected(String)
        }

        /// 選取結果與需要新增主檔的名稱，父層自行套用草稿
        @CasePathable
        enum Delegate: Equatable {

            /// 單選訂單來源
            ///
            /// - Parameter name: 被選定的來源名稱
            case orderSourceSelected(String)

            /// 單選商品類別
            ///
            /// - Parameter name: 已去除前後空白的類別名稱
            case categorySelected(String)

            /// 切換商品類別的選取狀態
            ///
            /// - Parameter name: 要切換的類別名稱
            case categoryToggled(String)

            /// 單選開團，空字串代表未歸團
            ///
            /// - Parameter name: 已去除前後空白的開團名稱
            case campaignSelected(String)

            /// 切換開團的選取狀態
            ///
            /// - Parameter name: 要切換的開團名稱
            case campaignToggled(String)

            /// 單選付款方式
            ///
            /// - Parameter name: 被選定的付款方式名稱
            case paymentMethodSelected(String)

            /// 單選對帳狀態
            ///
            /// - Parameter name: 被選定的對帳狀態名稱
            case reconciliationStatusSelected(String)

            /// 單選幣別
            ///
            /// - Parameter code: 被選定的 ISO 4217 幣別代碼
            case currencySelected(String)

            /// 選定要加入其他成本區的費用項目
            ///
            /// - Parameter name: 被選定的費用項目名稱
            case feeItemSelected(String)

            /// 請父層先寫入主檔，清單與草稿等成功回應再套用
            ///
            /// - Parameters:
            ///   - kind: 新增的主檔種類
            ///   - name: 已去除前後空白的名稱
            ///   - flags: 付款方式分類旗標，其他種類為 `.none`
            case addOptionRequested(kind: LookupKind, name: String, flags: PaymentMethodFlags)
        }
    }

    // MARK: - Body

    /// 組合選擇器路由繫結與畫面事件處理
    var body: some ReducerOf<Self> {
        BindingReducer()

        Reduce(core)
    }
}

// MARK: - Private Method

private extension OrderEditPickersFeature {

    /// 更新選項清單或路由，並將草稿選取請求交給父層
    ///
    /// - Parameters:
    ///   - state: 選擇器的目前狀態
    ///   - action: 繫結、畫面事件或父層請求
    /// - Returns: 交給父層的選取或新增選項請求
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .binding:
            return .none

        case .view(.addOrderSourceTapped(let name)):
            return add(name: name, kind: .orderSource, flags: .none)

        case .view(.addCategoryTapped(let name)):
            return add(name: name, kind: .category, flags: .none)

        case .view(.categorySelected(let name)):
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                return .none
            }
            return .send(.delegate(.categorySelected(trimmed)))

        case .view(.categoryToggled(let value)):
            return .send(.delegate(.categoryToggled(value)))

        case .view(.campaignSelected(let name)):
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return .send(.delegate(.campaignSelected(trimmed)))

        case .view(.campaignToggled(let value)):
            return .send(.delegate(.campaignToggled(value)))

        case .view(.addPaymentMethodTapped(let name, let flags)):
            return add(name: name, kind: .paymentMethod, flags: flags)

        case .view(.addReconciliationStatusTapped(let name)):
            return add(name: name, kind: .reconciliationStatus, flags: .none)

        case .view(.orderSourcePickerTapped):
            state.pickerRoute = .orderSource
            return .none

        case .view(.categoryPickerTapped):
            state.pickerRoute = .category
            return .none

        case .view(.campaignPickerTapped):
            state.pickerRoute = .campaign
            return .none

        case .view(.currencyPickerTapped):
            state.pickerRoute = .currency
            return .none

        case .view(.paymentMethodPickerTapped):
            state.pickerRoute = .paymentMethod
            return .none

        case .view(.reconciliationStatusPickerTapped):
            state.pickerRoute = .reconciliationStatus
            return .none

        case .view(.feeItemPickerTapped):
            state.pickerRoute = .feeItem
            return .none

        case .view(.orderSourceSelected(let value)):
            return .send(.delegate(.orderSourceSelected(value)))

        case .view(.paymentMethodSelected(let value)):
            return .send(.delegate(.paymentMethodSelected(value)))

        case .view(.reconciliationStatusSelected(let value)):
            return .send(.delegate(.reconciliationStatusSelected(value)))

        case .view(.currencySelected(let value)):
            return .send(.delegate(.currencySelected(value)))

        case .view(.feeItemSelected(let name)):
            return .send(.delegate(.feeItemSelected(name)))

        case .delegate:
            return .none
        }
    }

    /// 將非空名稱整理後請父層寫入主檔，清單與草稿保持原值
    ///
    /// - Parameters:
    ///   - name: 尚未去除前後空白的名稱
    ///   - kind: 要加入的主檔種類
    ///   - flags: 付款方式分類旗標
    /// - Returns: 帶整理後名稱的新增請求；空名稱不產生效果
    func add(name: String, kind: LookupKind, flags: PaymentMethodFlags) -> Effect<Action> {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .none
        }
        return .send(.delegate(.addOptionRequested(kind: kind, name: trimmed, flags: flags)))
    }
}
