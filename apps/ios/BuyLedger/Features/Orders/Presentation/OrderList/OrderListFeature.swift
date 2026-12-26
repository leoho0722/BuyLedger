//
//  OrderListFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation

/// 訂單清單的篩選、搜尋、批次勾選與日期分組
@Reducer
struct OrderListFeature {

    // MARK: - State

    /// 清單的唯讀資料、篩選與批次勾選
    @ObservableState
    struct State: Equatable {

        /// 容器、載入與寫入子層共用的唯讀訂單
        @SharedReader var orders: [LedgerOrder]

        /// 容器由 Root 同步的開團投影，清單只共用唯讀引用
        @SharedReader var campaigns: [Campaign]

        /// 用於過濾訂單列表的搜尋文字
        var searchText = ""

        /// 目前套用的狀態篩選
        var selectedStatus: OrderStatusFilter = .all

        /// 目前套用的日期區間篩選
        var selectedDatePeriod: OrderDatePeriod = .all

        /// 目前套用的商品類別集合；空集合代表全部類別
        var selectedCategories: Set<String> = []

        /// 目前套用的付款方式篩選；`nil` 代表全部付款方式
        var selectedPaymentMethod: String?

        /// 是否處於多選模式 (進入後列點擊改為勾選、顯示批次工具列)
        var isSelecting = false

        /// 多選模式下已勾選的訂單編號集合
        var selectedOrderIDs: Set<LedgerOrder.ID> = []

        /// 主檔端維護、供篩選使用的五種唯讀主檔目錄
        @SharedReader(.lookupCatalog) var lookupCatalog: LookupCatalog

        /// 是否已完成載入，由載入子層維護
        @SharedReader var hasLoaded: Bool

        /// 持續顯示的載入失敗訊息
        @SharedReader var errorMessage: LocalizedStringResource?

        /// 最近一次出現、重試或 Root 刷新時記錄的時間與行事曆
        var dateContext: OrderDateContext?

        /// 清單目前呈現的篩選目的地
        @Presents var destination: Destination.State?

        /// 依多選筆數顯示清單標題
        var navigationTitleKey: LocalizedStringResource {
            let count = selectedOrderIDs.count
            guard isSelecting else {
                return LocalizedStringResource("orders.list.title")
            }
            guard count > 0 else {
                return LocalizedStringResource("orders.edit.label.selectOrders")
            }
            return LocalizedStringResource(
                "orders.batch.message.selectedCount",
                defaultValue: "\(count)"
            )
        }

        /// 批次更新可選的狀態，依既有順序排列，已合併僅由合併流程寫入而排除
        var batchTargetStatuses: [OrderStatus] {
            OrderStatus.allCases.filter { $0 != .merged }
        }

        /// 已套用的日期、類別與付款方式
        var committedFilterSelection: OrderFilterSelection {
            OrderFilterSelection(
                datePeriod: selectedDatePeriod,
                categories: selectedCategories,
                paymentMethod: selectedPaymentMethod
            )
        }

        /// 已套用的搜尋與篩選條件值，供容器觀察篩選條件變化
        var filterConditions: FilterConditions {
            FilterConditions(
                searchText: searchText,
                status: selectedStatus,
                committedSelection: committedFilterSelection
            )
        }

        /// 是否已套用商品類別篩選
        var hasCategoryFilter: Bool {
            !selectedCategories.isEmpty
        }

        /// 是否已套用付款方式篩選
        var hasPaymentMethodFilter: Bool {
            selectedPaymentMethod != nil
        }

        /// 依記錄的日期與篩選條件取出的訂單
        var filteredOrders: [LedgerOrder] {
            guard let context = dateContext else {
                return []
            }
            return filteredOrders(context: context)
        }

        /// 主檔與訂單已使用的類別
        var availableCategories: [String] {
            OrdersListQuery.mergedCategories(orders: orders, catalog: lookupCatalog)
                .sorted { lhs, rhs in
                    lhs.localizedStandardCompare(rhs) == .orderedAscending
                }
        }

        /// 主檔或訂單是否含有可用類別
        var hasAvailableCategories: Bool {
            if !lookupCatalog.categories.isEmpty {
                return true
            }
            return orders.contains {
                $0.categories.contains {
                    !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                }
            }
        }

        /// 主檔與訂單已使用的付款方式
        var availablePaymentMethods: [PaymentMethodInfo] {
            OrdersListQuery.availablePaymentMethods(orders: orders, catalog: lookupCatalog)
        }

        /// 付款方式篩選 picker 顯示的名稱，順序與 `availablePaymentMethods` 相同
        var availablePaymentMethodNames: [String] {
            availablePaymentMethods.map(\.name)
        }

        /// 依載入結果解析清單顯示狀態
        var loadState: OrdersLoadState {
            if hasLoaded {
                return .loaded
            }
            if let errorMessage {
                return .failed(errorMessage)
            }
            return .loading
        }

        /// 建立清單的唯讀訂單與載入狀態
        ///
        /// - Parameters:
        ///   - orders: 共用訂單的唯讀引用
        ///   - campaigns: 容器提供的開團唯讀引用
        ///   - hasLoaded: 已載入的旗標
        ///   - errorMessage: 載入錯誤訊息
        init(
            orders: SharedReader<[LedgerOrder]>,
            campaigns: SharedReader<[Campaign]> = SharedReader(value: []),
            hasLoaded: SharedReader<Bool> = SharedReader(value: false),
            errorMessage: SharedReader<LocalizedStringResource?> = SharedReader(value: nil)
        ) {
            self._orders = orders
            self._campaigns = campaigns
            self._hasLoaded = hasLoaded
            self._errorMessage = errorMessage
        }

        /// 清單已套用的搜尋與篩選條件快照
        struct FilterConditions: Equatable {

            /// 已套用的搜尋文字
            let searchText: String

            /// 已套用的訂單狀態
            let status: OrderStatusFilter

            /// 已套用的日期、類別與付款方式
            let committedSelection: OrderFilterSelection
        }

        /// 提供已套用篩選的本地化摘要，窄版與寬版共用相同的文字規則
        ///
        /// - Parameter language: 畫面使用的語言
        /// - Returns: 本地化日期與全部提示，主檔名稱保留原文
        func filterSummary(language: AppLanguage) -> String {
            let selection = committedFilterSelection
            var parts: [String] = []
            if selection.datePeriod != .all {
                parts.append(language.resolve(selection.datePeriod.title))
            }
            let categories = selection.categories.sorted { lhs, rhs in
                lhs.localizedStandardCompare(rhs) == .orderedAscending
            }
            if categories.count >= 2 {
                parts.append(
                    language.resolve(
                        LocalizedStringResource(
                            "orders.filter.label.categoryCount",
                            defaultValue: "\(categories.count)"
                        )
                    )
                )
            } else if let category = categories.first {
                parts.append(category)
            }
            if let paymentMethod = selection.paymentMethod {
                parts.append(paymentMethod)
            }
            return parts.isEmpty
                ? language.resolve(LocalizedStringResource("common.action.label.all"))
                : parts.joined(separator: " · ")
        }

        /// 取得清單與工具列共用的單次篩選結果
        ///
        /// - Returns: 相同篩選結果的訂單、識別值與全選狀態
        func listSnapshot() -> OrderListSnapshot {
            let orders = filteredOrders
            let ids = orders.map(\.id)
            return OrderListSnapshot(
                orders: orders,
                ids: ids,
                // 非空篩選結果全部已勾選才為真，不排除篩選外的勾選
                isAllSelected: !ids.isEmpty && ids.allSatisfy { selectedOrderIDs.contains($0) }
            )
        }

        /// 以清單記錄的日期產生分組標題與訂單區段
        ///
        /// - Parameters:
        ///   - orders: 已篩選的訂單
        ///   - locale: 日期標題使用的語系
        /// - Returns: 由新到舊排列的日期區段；尚未記錄日期脈絡時為空
        func dateSections(of orders: [LedgerOrder], locale: Locale) -> [OrderDateSection] {
            guard let dateContext else {
                return []
            }
            return OrderDateSection.group(
                orders,
                referenceDate: dateContext.now,
                calendar: dateContext.calendar,
                locale: locale
            )
        }

        /// 更新清單與已開啟面板的日期脈絡，保留草稿
        ///
        /// - Parameter context: Root 或清單 reducer 提供的日期與行事曆
        mutating func refreshDateContext(_ context: OrderDateContext) {
            dateContext = context
            switch destination {
            case .filterSheet:
                destination?.modify(\.filterSheet) {
                    $0.dateContext = context
                }

            case .categoryPicker:
                destination?.modify(\.categoryPicker) {
                    $0.dateContext = context
                }

            case nil:
                break
            }
        }

        /// 套用跨功能篩選並保留付款方式篩選
        ///
        /// - Parameters:
        ///   - searchText: 客戶名稱搜尋；類別導覽時為空
        ///   - category: 精準類別；客戶導覽時為 `nil`
        mutating func applyFilterNavigation(searchText: String, category: String?) {
            self.searchText = searchText
            selectedStatus = .all
            selectedDatePeriod = .all
            selectedCategories = category.map { [$0] } ?? []
            syncCommittedSelection()
        }

        /// 將目前已套用篩選同步給面板，保留尚未套用的草稿
        mutating func syncCommittedSelection() {
            let selection = committedFilterSelection
            switch destination {
            case .filterSheet:
                destination?.modify(\.filterSheet) {
                    $0.committedFilterSelection = selection
                }

            case .categoryPicker:
                destination?.modify(\.categoryPicker) {
                    $0.committedCategories = selection.categories
                }

            case nil:
                break
            }
        }

        /// 商品類別篩選觸發鈕的標題，顯示單一類別名稱或項數，沒有選取時顯示「全部」
        ///
        /// - Parameter locale: 顯示標題使用的語系
        /// - Returns: 選取兩項以上時為項數，否則為排序後的第一項，沒有選取時為解析後的「全部」
        func categoryFilterTitle(locale: Locale) -> LocalizedStringResource {
            let language = AppLanguage(locale: locale)
            if selectedCategories.count >= 2 {
                return LocalizedStringResource(
                    "orders.filter.label.categoryCountFormat",
                    defaultValue: "\(selectedCategories.count)"
                )
            }
            let sortedCategories = selectedCategories.sorted { lhs, rhs in
                lhs.localizedStandardCompare(rhs) == .orderedAscending
            }
            let current = sortedCategories.first
                ?? language.resolve(LocalizedStringResource("common.action.label.all"))
            return LocalizedStringResource(
                "orders.filter.label.categoryFormat",
                defaultValue: "\(current)"
            )
        }

        /// 付款方式篩選觸發鈕的標題，顯示付款方式名稱原文，沒有選取時顯示「全部」
        ///
        /// - Parameter locale: 顯示標題使用的語系
        /// - Returns: 付款方式名稱保留原文，沒有選取時為解析後的「全部」
        func paymentMethodFilterTitle(locale: Locale) -> LocalizedStringResource {
            let language = AppLanguage(locale: locale)
            let current = selectedPaymentMethod
                ?? language.resolve(LocalizedStringResource("common.action.label.all"))
            return LocalizedStringResource(
                "orders.filter.label.paymentMethodFormat",
                defaultValue: "\(current)"
            )
        }

        /// 依記錄的時間與篩選條件篩選訂單，保留輸入順序
        ///
        /// - Parameter context: 篩選相對日期區間使用的現在時間與行事曆
        /// - Returns: 符合所有已套用條件的訂單
        private func filteredOrders(context: OrderDateContext) -> [LedgerOrder] {
            let normalizedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()

            return orders.filter { order in
                let isStatusMatch = selectedStatus.orderStatus.map {
                    $0 == order.status
                } ?? true
                guard isStatusMatch else {
                    return false
                }
                guard selectedDatePeriod.includes(
                    order.date,
                    referenceDate: context.now,
                    calendar: context.calendar
                ) else {
                    return false
                }
                let isCategoryMatch = selectedCategories.isEmpty
                    || !selectedCategories.isDisjoint(with: order.categories)
                guard isCategoryMatch else {
                    return false
                }
                let isPaymentMethodMatch = selectedPaymentMethod.map {
                    $0 == order.paymentMethod
                } ?? true
                guard isPaymentMethodMatch else {
                    return false
                }
                return normalizedQuery.isEmpty || order.searchableText.contains(normalizedQuery)
            }
        }
    }

    // MARK: - Action

    /// 清單畫面的互動與交給容器的請求
    enum Action: BindableAction {

        /// 清單與 picker 的雙向繫結
        ///
        /// - Parameter action: 欄位變更
        case binding(BindingAction<State>)

        /// 使用者的清單操作
        ///
        /// - Parameter action: 實際互動
        case view(View)

        /// 容器需要處理的請求
        ///
        /// - Parameter action: 操作請求
        case delegate(Delegate)

        /// 篩選目的地的呈現與子層事件
        ///
        /// - Parameter action: 暫存選擇、套用或關閉
        case destination(PresentationAction<Destination.Action>)

        /// 清單畫面送出的互動
        @CasePathable
        enum View {

            /// 清單出現
            case task

            /// 重試載入
            case retryTapped

            /// 使用者切換狀態篩選
            ///
            /// - Parameter filter: 要套用的訂單狀態篩選
            case statusFilterSelected(OrderStatusFilter)

            /// 使用者切換日期區間篩選
            ///
            /// - Parameter period: 要套用的日期區間
            case datePeriodSelected(OrderDatePeriod)

            /// 使用者切換付款方式篩選
            ///
            /// - Parameter paymentMethod: 付款方式；`nil` 表示全部付款方式
            case paymentMethodFilterSelected(String?)

            /// 使用者點擊 iPad (regular) 商品類別篩選 trigger，開啟類別 picker sheet
            case categoryPickerTapped

            /// 使用者點擊 iPhone (compact) 整合篩選 trigger，開啟篩選 sheet
            case filterSheetTapped

            /// 清除已套用的日期、付款方式與類別，保留狀態與搜尋
            case clearFiltersTapped

            /// 使用者輸入搜尋文字
            ///
            /// - Parameter text: 搜尋文字
            case searchTextChanged(String)

            /// 使用者點擊「編輯」按鈕，要求編輯指定訂單
            ///
            /// - Parameter id: 要編輯的訂單編號
            case editOrderTapped(LedgerOrder.ID)

            /// 使用者點擊「新訂單」按鈕，要求建立空白訂單
            case newOrderTapped

            /// 從訂單列或詳情頁開始合併
            ///
            /// - Parameter id: 要合併的訂單編號
            case mergeOrderTapped(LedgerOrder.ID)

            /// 進入／退出多選模式；退出時清空已選集合
            case selectionModeToggled

            /// 多選模式下切換單筆訂單的勾選狀態
            ///
            /// - Parameter id: 要切換勾選狀態的訂單編號
            case orderSelectionToggled(LedgerOrder.ID)

            /// 全選目前篩選後清單
            case selectAllTapped

            /// 清除目前已選集合
            case clearSelectionTapped

            /// 對已選訂單批次套用同一目標狀態 (目標清單已排除 `merged`)
            ///
            /// - Parameter status: 要套用的訂單狀態
            case batchStatusChanged(OrderStatus)

            /// 要求刪除指定訂單；先二次確認
            ///
            /// - Parameter id: 要刪除的訂單編號
            case deleteOrderTapped(LedgerOrder.ID)

            /// 使用者點擊「AI 總結」工具列按鈕
            case aiSummaryTapped
        }

        /// 交給容器的載入與操作請求
        @CasePathable
        enum Delegate: Equatable {

            /// 請容器決定呈現或寫入
            ///
            /// - Parameter request: 訂單操作
            case requested(OrderRequest)

            /// 畫面出現或重試，請容器載入共用資料
            case loadRequested
        }
    }

    // MARK: - Dependencies

    /// 清單出現或重試時使用的現在時間
    @Dependency(\.date) private var date

    /// 日期篩選與分組的行事曆
    @Dependency(\.calendar) private var calendar

    // MARK: - Body

    /// 組合清單繫結、互動與篩選子層
    var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce(core)
            .ifLet(\.$destination, action: \.destination)
    }
}

// MARK: - Private Method

private extension OrderListFeature {

    /// 依事件宣告順序處理清單互動與篩選子層委派
    ///
    /// - Parameters:
    ///   - state: 清單狀態
    ///   - action: 使用者操作或委派
    /// - Returns: 容器需要處理的請求
    func core(state: inout State, action: Action) -> Effect<Action> {
        defer {
            state.syncCommittedSelection()
        }
        switch action {
        case .binding:
            return .none

        case .view(.task), .view(.retryTapped):
            state.refreshDateContext(OrderDateContext(now: date.now, calendar: calendar))
            return .send(.delegate(.loadRequested))

        case .view(.statusFilterSelected(let filter)):
            state.selectedStatus = filter
            return .none

        case .view(.datePeriodSelected(let period)):
            state.selectedDatePeriod = period
            return .none

        case .view(.paymentMethodFilterSelected(let paymentMethod)):
            state.selectedPaymentMethod = paymentMethod
            return .none

        case .view(.categoryPickerTapped), .view(.filterSheetTapped):
            return presentFilterDestination(action: action, state: &state)

        case .view(.clearFiltersTapped):
            guard state.committedFilterSelection.isActive else {
                return .none
            }
            state.selectedDatePeriod = .all
            state.selectedCategories = []
            state.selectedPaymentMethod = nil
            return .none

        case .view(.searchTextChanged(let searchText)):
            state.searchText = searchText
            return .none

        case .view(.editOrderTapped(let id)):
            return .send(.delegate(.requested(.edit(id))))

        case .view(.newOrderTapped):
            return .send(.delegate(.requested(.create)))

        case .view(.mergeOrderTapped(let id)):
            return .send(.delegate(.requested(.merge(id))))

        case .view(.selectionModeToggled):
            state.isSelecting.toggle()
            if !state.isSelecting {
                state.selectedOrderIDs = []
            }
            return .none

        case .view(.orderSelectionToggled(let id)):
            if state.selectedOrderIDs.contains(id) {
                state.selectedOrderIDs.remove(id)
            } else {
                state.selectedOrderIDs.insert(id)
            }
            return .none

        case .view(.selectAllTapped):
            state.selectedOrderIDs = Set(state.filteredOrders.map(\.id))
            return .none

        case .view(.clearSelectionTapped):
            state.selectedOrderIDs = []
            return .none

        case .view(.batchStatusChanged(let status)):
            return requestBatchStatusChange(status, state: &state)

        case .view(.deleteOrderTapped(let id)):
            return .send(.delegate(.requested(.delete(id))))

        case .view(.aiSummaryTapped):
            return .send(.delegate(.requested(.aiSummary)))

        case .delegate:
            return .none

        case .destination(.presented(.filterSheet(.delegate(.applied(let selection))))):
            return applyFilterSelection(selection, state: &state)

        case .destination(.presented(.filterSheet(.delegate(.cancelled)))):
            state.destination = nil
            return .none

        case .destination(.presented(.categoryPicker(.delegate(.applied(let categories))))):
            if categories != state.selectedCategories {
                state.selectedCategories = categories
            }
            state.destination = nil
            return .none

        case .destination(.presented(.categoryPicker(.delegate(.cancelled)))):
            state.destination = nil
            return .none

        case .destination(.presented(.filterSheet)), .destination(.presented(.categoryPicker)),
                .destination(.dismiss):
            return .none
        }
    }

    /// 建立篩選目的地並刷新日期脈絡
    ///
    /// - Parameters:
    ///   - action: 開啟類別選擇器或篩選面板的操作
    ///   - state: 清單狀態
    /// - Returns: 目的地建立後回傳 `.none`
    func presentFilterDestination(action: Action, state: inout State) -> Effect<Action> {
        let context = state.dateContext ?? OrderDateContext(now: date.now, calendar: calendar)
        state.refreshDateContext(context)
        if case .view(.categoryPickerTapped) = action {
            state.destination = .categoryPicker(
                OrderCategoryPickerFeature.State(
                    orders: state.$orders,
                    campaigns: state.$campaigns,
                    lookupCatalog: state.$lookupCatalog,
                    committedCategories: state.selectedCategories,
                    dateContext: context
                )
            )
        } else {
            state.destination = .filterSheet(
                OrderFilterFeature.State(
                    orders: state.$orders,
                    campaigns: state.$campaigns,
                    lookupCatalog: state.$lookupCatalog,
                    committedFilterSelection: state.committedFilterSelection,
                    dateContext: context
                )
            )
        }
        return .none
    }

    /// 對已選訂單批次套用同一目標狀態並結束多選，有實際變更時請容器寫入
    ///
    /// - Parameters:
    ///   - newStatus: 批次套用的目標狀態
    ///   - state: 清單狀態
    /// - Returns: 有訂單變更時請容器寫入；目標為已合併或沒有變更時回傳 `.none`
    func requestBatchStatusChange(_ newStatus: OrderStatus, state: inout State) -> Effect<Action> {
        // `merged` 僅由合併流程寫入；批次目標清單已由 `batchTargetStatuses` 排除，此處為防衛
        guard newStatus != .merged else {
            return .none
        }

        let selectedIDs = state.selectedOrderIDs
        let changed = state.orders
            .filter { selectedIDs.contains($0.id) && $0.status != newStatus }
            .map { SeenOrder($0) }

        // 批次送出後結束多選，讓下一次多選從空白開始
        state.isSelecting = false
        state.selectedOrderIDs = []

        guard !changed.isEmpty else {
            return .none
        }
        return .send(
            .delegate(.requested(.batchStatusChange(orders: changed, status: newStatus)))
        )
    }

    /// 套用篩選面板提交的三欄選擇並關閉面板，與已套用值相同的欄位不重寫
    ///
    /// - Parameters:
    ///   - selection: 篩選面板委派的日期、類別與付款方式
    ///   - state: 清單狀態
    /// - Returns: 沒有後續效果，回傳 `.none`
    func applyFilterSelection(
        _ selection: OrderFilterSelection,
        state: inout State
    ) -> Effect<Action> {
        if selection.datePeriod != state.selectedDatePeriod {
            state.selectedDatePeriod = selection.datePeriod
        }
        if selection.categories != state.selectedCategories {
            state.selectedCategories = selection.categories
        }
        if selection.paymentMethod != state.selectedPaymentMethod {
            state.selectedPaymentMethod = selection.paymentMethod
        }
        state.destination = nil
        return .none
    }
}
