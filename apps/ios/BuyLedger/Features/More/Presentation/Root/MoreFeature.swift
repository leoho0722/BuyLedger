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

    /// 更多頁常駐的導覽與根功能提供的投影
    @ObservableState
    struct State: Equatable {

        /// 目前工具的唯一導覽元素，由入口選取決定
        var path = StackState<Path.State>()

        /// 主檔目錄的載入與新增流程，沒有自己的畫面
        var catalog = LookupCatalogFeature.State()

        /// 建立設定頁使用的偏好投影，只由根功能同步
        var preferences: SettingsSnapshot = .default

        /// 建立設定頁使用的辨識類型投影，只由根功能同步
        var biometryType: BiometricAuthService.BiometryKind = .unavailable

        /// 建立設定頁使用的版本文字
        let appVersion: String

        /// 目前工具對應的入口，由路徑推導；未開啟工具時為 `nil`
        var currentEntry: Entry? {
            guard let element = path.last else {
                return nil
            }
            switch element {
            case .customers:
                return .customers

            case .feeItemManagement:
                return .feeItems

            case .fx:
                return .fx

            case .lookupManagement(let lookup):
                switch lookup.kind {
                case .category:
                    return .categories

                case .reconciliationStatus:
                    return .reconciliationStatuses
                }

            case .orderSourceManagement:
                return .orderSources

            case .paymentMethodManagement:
                return .paymentMethods

            case .quote:
                return .quote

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

        /// 開啟設定頁；設定頁已開啟時保留既有狀態
        ///
        /// - Note: 根功能透過 `settingsRequested` 請求開啟，讓堆疊變更經過更多頁的 reducer
        mutating func showSettings() {
            guard currentEntry != .settings else {
                return
            }
            replaceDestination(with: makeSettingsElement())
        }

        /// 開啟入口對應的工具：同一工具保留既有狀態，不同工具替換根目的地
        ///
        /// - Parameters:
        ///   - entry: 被選取的入口
        ///   - makeCustomersHandle: 建立客戶頁的共用 Store，只在放入客戶頁元素時呼叫
        mutating func open(
            _ entry: Entry,
            makeCustomersHandle: () -> CustomersStoreFactory.Handle
        ) {
            guard currentEntry != entry else {
                return
            }
            replaceDestination(
                with: makeElement(for: entry, makeCustomersHandle: makeCustomersHandle)
            )
        }

        /// 清空根目的地，回到入口清單
        mutating func clearDestination() {
            path.removeAll()
        }

        /// 以新的元素取代目前的根目的地
        ///
        /// - Parameter element: 要放入的導覽元素
        private mutating func replaceDestination(with element: Path.State) {
            path.removeAll()
            path.append(element)
        }

        /// 依入口建立唯一導覽元素，工具狀態在每次開啟時重新建立
        ///
        /// - Parameters:
        ///   - entry: 要建立的入口
        ///   - makeCustomersHandle: 建立客戶頁的共用 Store
        /// - Returns: 對應入口的導覽元素
        private func makeElement(
            for entry: Entry,
            makeCustomersHandle: () -> CustomersStoreFactory.Handle
        ) -> Path.State {
            switch entry {
            case .fx:
                .fx(FxFeature.State())

            case .customers:
                .customers(CustomersElement.State(handle: makeCustomersHandle()))

            case .quote:
                .quote(QuoteFeature.State())

            case .orderSources:
                .orderSourceManagement(OrderSourceManagementFeature.State())

            case .categories:
                .lookupManagement(LookupManagementFeature.State(kind: .category))

            case .paymentMethods:
                .paymentMethodManagement(PaymentMethodManagementFeature.State())

            case .feeItems:
                .feeItemManagement(FeeItemManagementFeature.State())

            case .reconciliationStatuses:
                .lookupManagement(LookupManagementFeature.State(kind: .reconciliationStatus))

            case .settings:
                makeSettingsElement()
            }
        }

        /// 以目前的偏好與裝置資料建立設定頁元素
        ///
        /// - Returns: 設定頁的導覽元素
        private func makeSettingsElement() -> Path.State {
            .settings(
                SettingsFeature.State(
                    snapshot: preferences,
                    appVersion: appVersion,
                    biometryType: biometryType
                )
            )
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

        /// 更多頁可送出的使用者操作
        @CasePathable
        enum View: Equatable {

            /// 入口列的選取變更，`nil` 代表使用者離開目前工具
            ///
            /// - Parameter entry: 被選取的入口，`nil` 代表離開
            case entrySelected(Entry?)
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

            /// 客戶頁選定要查看的客戶
            ///
            /// - Parameter name: 客戶名稱
            case customerSelected(String)

            /// 指定種類的主檔已改名
            ///
            /// - Parameters:
            ///   - kind: 發出改名的主檔種類
            ///   - rename: 原名與新名
            case lookupItemRenamed(kind: LookupKind, rename: LookupItemRename)

            /// 付款方式更正已寫入完成
            ///
            /// - Parameter plan: 已正規化的寫入內容
            case paymentMethodEdited(PaymentMethodEditPlan)

            /// 費用項目改名或合併已寫入完成，交易同時回傳費用清單被改寫的訂單
            ///
            /// - Parameter orders: 交易回傳的已改寫訂單，不含照片，由根畫面原樣替換記憶體內的訂單
            case feeItemOrdersRewritten([LedgerOrder])

            /// 設定頁已保存完整偏好
            ///
            /// - Parameter snapshot: 此次實際保存的偏好
            case preferencesChanged(SettingsSnapshot)
        }
    }

    // MARK: - Dependencies

    /// 放入客戶頁元素時建立它的共用 Store
    @Dependency(\.customersStoreFactory) private var customersStoreFactory

    // MARK: - Body

    /// 組合分頁邏輯與堆疊子畫面，元素移除時由 TCA 取消子畫面的 effect
    var body: some ReducerOf<Self> {
        Scope(state: \.catalog, action: \.catalog) {
            LookupCatalogFeature()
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

    /// 更多頁可以推入的八種子畫面
    @Reducer
    enum Path {

        /// 客戶名單
        ///
        /// - Parameter feature: 持有客戶頁共用 Store 的元素
        case customers(CustomersElement)

        /// 費用項目的管理畫面
        ///
        /// - Parameter feature: 費用項目自己的管理功能
        case feeItemManagement(FeeItemManagementFeature)

        /// 匯率工具
        ///
        /// - Parameter feature: 每次進入重新建立的匯率功能
        case fx(FxFeature)

        /// 商品類別與對帳狀態共用的管理畫面
        ///
        /// - Parameter feature: 帶有主檔種類的管理功能
        case lookupManagement(LookupManagementFeature)

        /// 訂單來源的管理畫面
        ///
        /// - Parameter feature: 訂單來源自己的管理功能
        case orderSourceManagement(OrderSourceManagementFeature)

        /// 付款方式的管理畫面
        ///
        /// - Parameter feature: 付款方式自己的管理功能
        case paymentMethodManagement(PaymentMethodManagementFeature)

        /// 報價試算
        ///
        /// - Parameter feature: 每次進入重新建立的報價功能
        case quote(QuoteFeature)

        /// 設定頁
        ///
        /// - Parameter feature: 由目前偏好與裝置資料建立的設定功能
        case settings(SettingsFeature)
    }

    /// 更多頁的入口，依管理 Feature 列出：付款方式、訂單來源與費用項目各自一個，商品類別與對帳狀態共用管理畫面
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
        case .navigate(.ordersOfCustomer(let customerName)):
            .delegate(.customerSelected(customerName))
        }
    }
}

extension MoreFeature.Path.State {

    /// 這個元素持有的共用 Store，沒有持有時是 `nil`
    ///
    /// 逐一列出每種工具，新增工具時編譯器要求在此決定
    ///
    /// - Parameter embed: 把更多頁事件包成父層事件
    /// - Returns: 元素持有的共用 Store
    func sharedStore<ParentAction: SendableMetatype>(
        embed: @escaping @MainActor (_ action: MoreFeature.Action) -> ParentAction
    ) -> SharedStoreEntry<ParentAction>? {
        switch self {
        case .customers(let element):
            SharedStoreEntry(element.handle) { output in
                embed(MoreFeature.action(forCustomers: output))
            }

        case .feeItemManagement, .fx, .lookupManagement, .orderSourceManagement,
            .paymentMethodManagement, .quote, .settings:
            nil
        }
    }
}

// MARK: - Private Method

private extension MoreFeature {

    /// 開啟或清空入口對應的工具，處理根功能請求並轉送子畫面的跨功能委派
    ///
    /// - Parameters:
    ///   - state: 更多頁的導覽與投影
    ///   - action: 入口、委派或堆疊事件
    /// - Returns: 要交給根功能的委派，沒有時回傳空效果
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .view(.entrySelected(let entry)):
            if let entry {
                // 只有真的建立客戶頁時才取用工廠
                state.open(entry) {
                    customersStoreFactory.make()
                }
            } else {
                state.clearDestination()
            }
            return .none

        case .delegate:
            return .none

        case .path(.element(id: _, action: .customers(.delegate(let output)))):
            return .send(Self.action(forCustomers: output))

        case .path(
            .element(id: let id, action: .lookupManagement(.delegate(.itemRenamed(let rename))))
        ):
            guard let kind = state.path[id: id, case: \.lookupManagement]?.kind else {
                return .none
            }
            return .send(.delegate(.lookupItemRenamed(kind: kind.lookupKind, rename: rename)))

        case .path(
            .element(
                id: _,
                action: .orderSourceManagement(.delegate(.itemRenamed(let rename)))
            )
        ):
            return .send(.delegate(.lookupItemRenamed(kind: .orderSource, rename: rename)))

        case .path(
            .element(
                id: _,
                action: .paymentMethodManagement(.delegate(.paymentMethodEdited(let plan)))
            )
        ):
            return .send(.delegate(.paymentMethodEdited(plan)))

        case .path(
            .element(
                id: _,
                action: .feeItemManagement(.delegate(.feeItemOrdersRewritten(let orders)))
            )
        ):
            return .send(.delegate(.feeItemOrdersRewritten(orders)))

        case .path(
            .element(id: _, action: .settings(.delegate(.preferencesChanged(let snapshot))))
        ):
            return .send(.delegate(.preferencesChanged(snapshot)))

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
            state.showSettings()
            return .none
        }
    }
}
