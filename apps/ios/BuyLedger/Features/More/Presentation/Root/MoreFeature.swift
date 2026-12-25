//
//  MoreFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

import BuyLedgerSharedPresentation
import ComposableArchitecture

/// 更多分頁的殼層導覽，建立子畫面並轉送跨功能委派
@Reducer
struct MoreFeature {

    // MARK: - State

    /// 更多頁常駐的導覽與子畫面狀態
    @ObservableState
    struct State: Equatable {

        /// 目前工具的唯一導覽元素，由入口選取決定
        var path = StackState<Path.State>()

        /// 主檔目錄的載入與新增流程，沒有自己的畫面
        var catalog = LookupCatalogFeature.State()

        /// 資料遷移狀態頁的內容，返回設定頁時保留，離開設定頁時清空
        var migrationStatus = MigrationStatusFeature.State()

        /// 設定頁之上是否推入了資料遷移狀態頁
        var isMigrationStatusPresented = false

        /// 建立設定頁使用的版本文字
        let appVersion: String

        /// 目前工具對應的入口，由路徑推導；未開啟工具時為 `nil`
        var currentEntry: Entry? {
            guard let element = path.last else {
                return nil
            }
            switch element {
            case .categoryManagement:
                return .categories

            case .customers:
                return .customers

            case .feeItemManagement:
                return .feeItems

            case .fx:
                return .fx

            case .orderSourceManagement:
                return .orderSources

            case .paymentMethodManagement:
                return .paymentMethods

            case .quote:
                return .quote

            case .reconciliationStatusManagement:
                return .reconciliationStatuses

            case .settings:
                return .settings
            }
        }

        /// 建立沒有開啟任何工具的分頁
        ///
        /// - Parameter appVersion: 設定頁要呈現的 App 版本
        init(appVersion: String) {
            self.appVersion = appVersion
        }

        /// 開啟入口對應的工具：同一工具保留既有狀態，不同工具替換根目的地
        ///
        /// - Note: 根功能透過 `settingsRequested` 請求開啟設定頁，讓堆疊變更經過更多頁的 reducer
        /// - Parameters:
        ///   - entry: 被選取的入口
        ///   - makeElement: 建立入口的導覽元素，只在需要放入新的元素時呼叫
        mutating func open(_ entry: Entry, makeElement: (_ entry: Entry) -> Path.State) {
            guard currentEntry != entry else {
                return
            }
            clearDestination()
            path.append(makeElement(entry))
        }

        /// 清空根目的地，回到入口清單
        mutating func clearDestination() {
            path.removeAll()
            resetMigrationStatus()
        }

        /// 收起資料遷移狀態頁並清空內容
        private mutating func resetMigrationStatus() {
            isMigrationStatusPresented = false
            migrationStatus = MigrationStatusFeature.State()
        }
    }

    // MARK: - Action

    /// 更多頁的入口操作、交給根功能的意圖與子畫面事件
    enum Action {

        /// 更多頁自己送出的操作
        ///
        /// - Parameter action: 使用者選取的入口
        case view(View)

        /// 交給根功能的跨功能意圖
        ///
        /// - Parameter action: 子畫面完成後要轉送的意圖
        case delegate(Delegate)

        /// 更多頁堆疊內的子畫面事件
        ///
        /// - Parameter action: 導覽或子畫面事件
        case path(StackActionOf<Path>)

        /// 主檔目錄子功能的請求與回應
        ///
        /// - Parameter action: 主檔目錄的事件
        case catalog(LookupCatalogFeature.Action)

        /// 根功能要求先確認主檔目錄已讀取，再載入訂單
        case catalogLoadRequested

        /// 根功能轉來的帳本變更通知，由主檔目錄決定要不要重新讀取
        ///
        /// - Parameter sequence: 通知帶來的變更序號
        case catalogRefreshRequested(sequence: Int64)

        /// 根功能要求新增訂單表單的主檔選項
        ///
        /// - Parameter request: 發起表單的識別值、主檔種類與新增項目
        case optionAdditionRequested(LookupAdditionRequest)

        /// 根功能要求開啟設定頁，例如從訂單頁的 AI 設定提示前往設定
        case settingsRequested

        /// 資料遷移狀態頁的事件
        ///
        /// - Parameter action: 狀態頁的畫面事件或引擎回報的內容
        case migrationStatus(MigrationStatusFeature.Action)

        /// 設定頁要求在它之上推入資料遷移狀態頁
        case migrationStatusRequested

        /// 更多頁可送出的使用者操作
        @CasePathable
        enum View: Equatable {

            /// 入口列的選取變更，`nil` 代表使用者離開目前工具
            ///
            /// - Parameter entry: 被選取的入口，`nil` 代表離開
            case entrySelected(Entry?)

            /// 使用者從資料遷移狀態頁返回設定頁
            case migrationStatusDismissed
        }

        /// 子畫面需要根功能處理的意圖
        @CasePathable
        enum Delegate: Equatable {

            /// 主檔目錄已讀取完成，可以繼續載入訂單
            case catalogLoadFinished

            /// 主檔新增已完成，原樣交回根功能
            ///
            /// - Parameters:
            ///   - request: 原新增請求，保留發起表單的識別值
            ///   - isStored: 是否寫入成功
            case optionAdditionCompleted(request: LookupAdditionRequest, isStored: Bool)

            /// 工具要求前往更多頁以外的畫面
            ///
            /// - Parameter destination: 要前往的目的地
            case navigationRequested(AppDestination)

            /// 使用者在設定頁修改了偏好
            ///
            /// - Parameter snapshot: 修改後的完整偏好
            case preferencesChanged(SettingsSnapshot)
        }
    }

    // MARK: - Dependencies

    /// 放入客戶頁元素時建立它的共用 Store
    @Dependency(\.customersStoreFactory) private var customersStoreFactory

    /// 放入費用項目管理頁元素時建立它的共用 Store
    @Dependency(\.feeItemManagementStoreFactory) private var feeItemManagementStoreFactory

    /// 放入匯率頁元素時建立它的共用 Store
    @Dependency(\.fxStoreFactory) private var fxStoreFactory

    /// 放入商品類別或對帳狀態管理頁元素時建立它的共用 Store
    @Dependency(\.lookupManagementStoreFactory) private var lookupManagementStoreFactory

    /// 放入訂單來源管理頁元素時建立它的共用 Store
    @Dependency(\.orderSourceManagementStoreFactory) private var orderSourceManagementStoreFactory

    /// 放入付款方式管理頁元素時建立它的共用 Store
    @Dependency(\.paymentMethodManagementStoreFactory)
    private var paymentMethodManagementStoreFactory

    /// 放入報價頁元素時建立它的共用 Store
    @Dependency(\.quoteStoreFactory) private var quoteStoreFactory

    /// 放入設定頁元素時建立它的共用 Store
    @Dependency(\.settingsStoreFactory) private var settingsStoreFactory

    // MARK: - Body

    /// 組合分頁邏輯與堆疊子畫面，元素移除時由 TCA 取消子畫面的 effect
    var body: some ReducerOf<Self> {
        Scope(state: \.catalog, action: \.catalog) {
            LookupCatalogFeature()
        }

        Scope(state: \.migrationStatus, action: \.migrationStatus) {
            MigrationStatusFeature()
        }

        Reduce(core)
            .forEach(\.path, action: \.path)
    }
}

// MARK: - Nested Types

extension MoreFeature {

    /// 客戶頁的導覽元素
    typealias CustomersElement = SharedStoreElementFeature<
        CustomersViewState,
        any SharedPresentation.customers.CustomersIntent,
        CustomersViewOutput
    >

    /// 費用項目管理頁的導覽元素，沒有輸出
    typealias FeeItemManagementElement = SharedStoreElementFeature<
        FeeItemManagementViewState,
        any SharedPresentation.lookups.feeitems.FeeItemManagementIntent,
        Never
    >

    /// 匯率頁的導覽元素，沒有輸出
    typealias FxElement = SharedStoreElementFeature<
        FxViewState,
        any SharedPresentation.fx.FxIntent,
        Never
    >

    /// 商品類別與對帳狀態管理頁的導覽元素，沒有輸出
    typealias LookupManagementElement = SharedStoreElementFeature<
        LookupManagementViewState,
        any SharedPresentation.lookups.management.LookupManagementIntent,
        Never
    >

    /// 訂單來源管理頁的導覽元素，沒有輸出
    typealias OrderSourceManagementElement = SharedStoreElementFeature<
        OrderSourceManagementViewState,
        any SharedPresentation.lookups.ordersources.OrderSourceManagementIntent,
        Never
    >

    /// 付款方式管理頁的導覽元素，沒有輸出
    typealias PaymentMethodManagementElement = SharedStoreElementFeature<
        PaymentMethodManagementViewState,
        any SharedPresentation.lookups.paymentmethods.PaymentMethodManagementIntent,
        Never
    >

    /// 報價頁的導覽元素，沒有輸出
    typealias QuoteElement = SharedStoreElementFeature<
        QuoteViewState,
        any SharedPresentation.quote.QuoteIntent,
        Never
    >

    /// 設定頁的導覽元素
    typealias SettingsElement = SharedStoreElementFeature<
        SettingsViewState,
        any SharedPresentation.settings.SettingsIntent,
        SettingsViewOutput
    >

    /// 更多頁可以推入的子畫面，每個入口各一種
    @Reducer
    enum Path {

        /// 商品類別的管理畫面
        ///
        /// - Parameter feature: 持有主檔管理頁共用 Store 的元素
        case categoryManagement(LookupManagementElement)

        /// 客戶名單
        ///
        /// - Parameter feature: 持有客戶頁共用 Store 的元素
        case customers(CustomersElement)

        /// 費用項目的管理畫面
        ///
        /// - Parameter feature: 持有費用項目管理頁共用 Store 的元素
        case feeItemManagement(FeeItemManagementElement)

        /// 匯率工具
        ///
        /// - Parameter feature: 持有匯率頁共用 Store 的元素，每次進入重新建立
        case fx(FxElement)

        /// 訂單來源的管理畫面
        ///
        /// - Parameter feature: 持有訂單來源管理頁共用 Store 的元素
        case orderSourceManagement(OrderSourceManagementElement)

        /// 付款方式的管理畫面
        ///
        /// - Parameter feature: 持有付款方式管理頁共用 Store 的元素
        case paymentMethodManagement(PaymentMethodManagementElement)

        /// 報價試算
        ///
        /// - Parameter feature: 持有報價頁共用 Store 的元素，每次進入重新建立
        case quote(QuoteElement)

        /// 對帳狀態的管理畫面，和商品類別共用同一種元素
        ///
        /// - Parameter feature: 持有主檔管理頁共用 Store 的元素
        case reconciliationStatusManagement(LookupManagementElement)

        /// 設定頁
        ///
        /// - Parameter feature: 持有設定頁共用 Store 的元素
        case settings(SettingsElement)
    }

    /// 更多頁的入口，五種主檔各一個；商品類別與對帳狀態共用同一種管理畫面
    enum Entry: Hashable {

        /// 匯率工具
        case fx

        /// 客戶名單
        case customers

        /// 報價試算
        case quote

        /// 訂單來源主檔
        case orderSources

        /// 商品類別主檔
        case categories

        /// 付款方式主檔
        case paymentMethods

        /// 費用項目主檔
        case feeItems

        /// 對帳狀態主檔
        case reconciliationStatuses

        /// 設定
        case settings
    }
}

// MARK: - Equatable

extension MoreFeature.Path.State: Equatable {}

// MARK: - Internal Method

extension MoreFeature {

    /// 把客戶頁的輸出轉成更多頁事件，收到 `.delegate` 與移除元素時補送都經過這裡
    ///
    /// - Parameter output: 客戶頁共用 Store 的輸出
    /// - Returns: 更多頁事件
    static func action(forCustomers output: CustomersViewOutput) -> Action {
        switch output {
        case .navigate(let destination):
            .delegate(.navigationRequested(destination))
        }
    }

    /// 把設定頁的輸出轉成更多頁事件，收到 `.delegate` 與移除元素時補送都經過這裡
    ///
    /// - Parameter output: 設定頁共用 Store 的輸出
    /// - Returns: 更多頁事件
    static func action(forSettings output: SettingsViewOutput) -> Action {
        switch output {
        case .navigate(.migrationStatus):
            .migrationStatusRequested

        case .navigate(let destination):
            .delegate(.navigationRequested(destination))

        case .preferencesChanged(let snapshot):
            .delegate(.preferencesChanged(snapshot))
        }
    }
}

extension MoreFeature.Path.State {

    /// 這個元素持有的共用 Store
    ///
    /// 逐一列出每種工具，新增工具時編譯器要求在此決定
    ///
    /// - Parameter embed: 把更多頁事件包成父層事件
    /// - Returns: 元素持有的共用 Store
    func sharedStore<ParentAction: SendableMetatype>(
        embed: @escaping @MainActor (_ action: MoreFeature.Action) -> ParentAction
    ) -> SharedStoreEntry<ParentAction> {
        switch self {
        case .categoryManagement(let element), .reconciliationStatusManagement(let element):
            SharedStoreEntry(element.handle)

        case .customers(let element):
            SharedStoreEntry(element.handle) { output in
                embed(MoreFeature.action(forCustomers: output))
            }

        case .feeItemManagement(let element):
            SharedStoreEntry(element.handle)

        case .fx(let element):
            SharedStoreEntry(element.handle)

        case .orderSourceManagement(let element):
            SharedStoreEntry(element.handle)

        case .paymentMethodManagement(let element):
            SharedStoreEntry(element.handle)

        case .quote(let element):
            SharedStoreEntry(element.handle)

        case .settings(let element):
            SharedStoreEntry(element.handle) { output in
                embed(MoreFeature.action(forSettings: output))
            }
        }
    }
}

// MARK: - Private Method

private extension MoreFeature {

    /// 開啟或清空入口對應的工具，處理根功能請求並轉送子畫面的跨功能委派
    ///
    /// - Parameters:
    ///   - state: 更多頁的導覽與子畫面狀態
    ///   - action: 入口、委派或堆疊事件
    /// - Returns: 要交給根功能的委派，沒有時回傳空效果
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .view(.entrySelected(let entry)):
            if let entry {
                open(entry, state: &state)
            } else {
                state.clearDestination()
            }
            return .none

        case .view(.migrationStatusDismissed):
            state.isMigrationStatusPresented = false
            return .none

        case .delegate:
            return .none

        case .path(.element(id: _, action: .customers(.delegate(let output)))):
            return .send(Self.action(forCustomers: output))

        case .path(.element(id: _, action: .settings(.delegate(let output)))):
            return .send(Self.action(forSettings: output))

        case .path:
            return .none

        case .catalog(.delegate(.loadFinished)):
            return .send(.delegate(.catalogLoadFinished))

        case .catalog(.delegate(.additionCompleted(let request, let isStored))):
            return .send(.delegate(.optionAdditionCompleted(request: request, isStored: isStored)))

        case .catalog:
            return .none

        case .catalogLoadRequested:
            return .send(.catalog(.loadRequested))

        case .catalogRefreshRequested(let sequence):
            return .send(.catalog(.refreshRequested(sequence: sequence)))

        case .optionAdditionRequested(let request):
            return .send(.catalog(.additionRequested(request)))

        case .settingsRequested:
            open(.settings, state: &state)
            return .none

        case .migrationStatus:
            return .none

        case .migrationStatusRequested:
            // 設定頁離開時補送的要求晚於移除，不推入別的工具
            guard state.currentEntry == .settings else {
                return .none
            }
            state.isMigrationStatusPresented = true
            return .none
        }
    }

    /// 開啟入口對應的工具，設定頁使用分頁狀態的 App 版本；同一工具已經開著時不建立新的元素，也不取用工廠
    ///
    /// - Parameters:
    ///   - entry: 要開啟的入口
    ///   - state: 更多頁的導覽與子畫面狀態
    func open(_ entry: Entry, state: inout State) {
        let appVersion = state.appVersion
        state.open(entry) {
            makeElement(for: $0, appVersion: appVersion)
        }
    }

    /// 依入口建立唯一導覽元素，工具狀態在每次開啟時重新建立；只有走到該入口才取用它的工廠
    ///
    /// - Parameters:
    ///   - entry: 要建立的入口
    ///   - appVersion: 設定頁要呈現的 App 版本
    /// - Returns: 對應入口的導覽元素
    func makeElement(for entry: Entry, appVersion: String) -> Path.State {
        switch entry {
        case .fx:
            .fx(FxElement.State(handle: fxStoreFactory.make()))

        case .customers:
            .customers(CustomersElement.State(handle: customersStoreFactory.make()))

        case .quote:
            .quote(QuoteElement.State(handle: quoteStoreFactory.make()))

        case .orderSources:
            .orderSourceManagement(
                OrderSourceManagementElement.State(
                    handle: orderSourceManagementStoreFactory.make()
                )
            )

        case .categories:
            .categoryManagement(
                LookupManagementElement.State(handle: lookupManagementStoreFactory.make(.category))
            )

        case .paymentMethods:
            .paymentMethodManagement(
                PaymentMethodManagementElement.State(
                    handle: paymentMethodManagementStoreFactory.make()
                )
            )

        case .feeItems:
            .feeItemManagement(
                FeeItemManagementElement.State(handle: feeItemManagementStoreFactory.make())
            )

        case .reconciliationStatuses:
            .reconciliationStatusManagement(
                LookupManagementElement.State(
                    handle: lookupManagementStoreFactory.make(.reconciliationStatus)
                )
            )

        case .settings:
            .settings(SettingsElement.State(handle: settingsStoreFactory.make(appVersion)))
        }
    }
}
