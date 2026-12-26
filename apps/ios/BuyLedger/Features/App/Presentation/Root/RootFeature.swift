//
//  RootFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import ComposableArchitecture

/// App 根層級狀態與導覽
@Reducer
struct RootFeature {

    // MARK: - State

    /// App 根層級狀態
    @ObservableState
    struct State: Equatable {

        /// SwiftData 要先復原才能繼續時的阻斷畫面；`nil` 時才可呈現正常導覽
        @Presents var persistenceFailure: PersistenceFailureFeature.State?

        /// 目前選取的主要分頁
        var selectedTab: RootTab = .dashboard

        /// 啟動時載入、由設定委派更新的完整偏好
        var preferences: SettingsSnapshot

        /// 常駐殼層的鎖定與解鎖狀態
        var appLock: AppLockFeature.State

        /// 啟動載入與幣別快取的子功能狀態
        var launch = RootLaunchFeature.State()

        /// 訂單功能狀態
        var orders: OrdersFeature.State

        /// 開團功能狀態，其中的訂單投影 ``CampaignFeature/State/orders`` 隨訂單變更同步
        var campaigns = CampaignFeature.State()

        /// 總覽頁的共用 Store 元素，只在關卡是 `ready` 時存在
        var dashboard: DashboardElement.State?

        /// 分析頁的共用 Store 元素，只在關卡是 `ready` 時存在
        var insights: InsightsElement.State?

        /// 更多頁的堆疊導覽與子畫面狀態
        var more: MoreFeature.State

        /// 進行中的訂單數量，顯示在側邊欄「訂單」分頁的紅色徽章
        var activeOrderCount: Int {
            orders.orders.count { OrderStatus.activeStatuses.contains($0.status) }
        }

        /// 目前 state 裡所有的共用 Store，依畫面順序
        var sharedStores: SharedStoreList<RootFeature.Action> {
            var entries: [SharedStoreEntry<RootFeature.Action>] = []
            if let dashboard {
                entries.append(
                    SharedStoreEntry(dashboard.handle) { RootFeature.action(forDashboard: $0) }
                )
            }
            entries += orders.presentation.sharedStores {
                RootFeature.Action.orders(.presentation($0))
            }
            if let insights {
                entries.append(
                    SharedStoreEntry(insights.handle) { RootFeature.action(forInsights: $0) }
                )
            }
            entries += more.path.compactMap { element in
                element.sharedStore { RootFeature.Action.more($0) }
            }
            return SharedStoreList(entries)
        }

        /// 依關卡與設定狀態初始化畫面
        ///
        /// - Parameters:
        ///   - launchGate: 第一個畫面使用的關卡
        ///   - preferences: 啟動時已載入的完整偏好
        ///   - appVersion: App 版本與建置號顯示文字
        ///   - orders: 建立容器時帶入的訂單功能狀態
        init(
            launchGate: MigrationStatus.LaunchGate = .ready,
            preferences: SettingsSnapshot = .default,
            appVersion: String = "—",
            orders: OrdersFeature.State = OrdersFeature.State()
        ) {
            self.preferences = preferences
            self.orders = orders
            appLock = AppLockFeature.State(
                isBiometricUnlockEnabled: preferences.isBiometricUnlockEnabled,
                isLocked: preferences.isBiometricUnlockEnabled
            )
            more = MoreFeature.State(appVersion: appVersion)
            launch.updateGate(to: launchGate)
            if launchGate == .legacyStoreUnavailable {
                persistenceFailure = PersistenceFailureFeature.State()
            }
            self.orders.defaultCurrency = preferences.defaultCurrency
            self.orders.aiSummarySettings = OrderAISummarySettings(
                isEnabled: preferences.isAISummaryEnabled,
                provider: preferences.aiSummaryProvider,
                model: preferences.aiSummaryModel
            )
        }
    }

    // MARK: - Action

    /// App 根層級可處理的事件，依送出者與子層分組
    enum Action {

        /// 根導覽宿主送出的畫面事件
        ///
        /// - Parameter action: 啟動或切換導覽的操作
        case view(View)

        /// 殼層鎖定與場景生命週期事件
        ///
        /// - Parameter action: 鎖定功能送出的事件
        case appLock(AppLockFeature.Action)

        /// 開團功能事件
        ///
        /// - Parameter action: 開團功能送出的事件
        case campaigns(CampaignFeature.Action)

        /// 總覽頁元素的事件
        ///
        /// - Parameter action: 元素送出的事件
        case dashboard(DashboardElement.Action)

        /// 總覽頁共用 Store 的輸出；元素已經移除時也要處理，所以不掛在元素底下
        ///
        /// - Parameter output: 要處理的輸出
        case dashboardOutput(DashboardViewOutput)

        /// 分析頁元素的事件
        ///
        /// - Parameter action: 元素送出的事件
        case insights(InsightsElement.Action)

        /// 分析頁共用 Store 的輸出；元素已經移除時也要處理，所以不掛在元素底下
        ///
        /// - Parameter output: 要處理的輸出
        case insightsOutput(InsightsViewOutput)

        /// 啟動載入功能事件
        ///
        /// - Parameter action: 啟動載入功能送出的事件
        case launch(RootLaunchFeature.Action)

        /// 更多頁堆疊與子畫面委派
        ///
        /// - Parameter action: 更多頁功能送出的事件
        case more(MoreFeature.Action)

        /// 訂單功能事件
        ///
        /// - Parameter action: 訂單功能送出的事件
        case orders(OrdersFeature.Action)

        /// 持久層失敗時的復原流程
        ///
        /// - Parameter action: 阻斷畫面的呈現或復原事件
        case persistenceFailure(PresentationAction<PersistenceFailureFeature.Action>)

        /// 根導覽宿主的使用者操作
        @CasePathable
        enum View: Equatable {

            /// 主內容出現之前的空白畫面出現：判斷主內容能不能出現
            case launchGateAppeared

            /// 根畫面出現：建立還沒有的常駐分頁 Store，各分頁載入資料 (訂單等主檔目錄讀完才載入)，刷新共用幣別清單並監聽重大時間變更
            case task

            /// 原生根分頁切換主要分頁，保留「更多」堆疊
            ///
            /// - Parameter tab: 要切換到的主要分頁
            case tabSelected(RootTab)
        }
    }

    // MARK: - Dependencies

    /// 跨頁導覽使用的目前時間；測試可注入固定值
    @Dependency(\.date) private var date

    /// 跨頁建立訂單時使用的表單識別值
    @Dependency(\.uuid) private var uuid

    /// 跨頁篩選訂單時使用的行事曆
    @Dependency(\.calendar) private var calendar

    /// 建立總覽頁的共用 Store
    @Dependency(\.dashboardStoreFactory) private var dashboardStoreFactory

    /// 建立分析頁的共用 Store
    @Dependency(\.insightsStoreFactory) private var insightsStoreFactory

    // MARK: - Body

    /// reducer 的骨架，只負責組合；保留 `CombineReducers` 讓尾端 `onChange` 在子層變更後才同步投影
    ///
    /// 關閉共用 Store 的 `onChange` 放在最外層、也是最後一個，才比對得到前面所有的變更，包括關卡改變時放入或移除的常駐分頁 Store
    var body: some ReducerOf<Self> {
        CombineReducers {
            Scope(state: \.appLock, action: \.appLock) {
                AppLockFeature()
            }

            Scope(state: \.launch, action: \.launch) {
                RootLaunchFeature()
            }

            Scope(state: \.orders, action: \.orders) {
                OrdersFeature()
            }

            Scope(state: \.campaigns, action: \.campaigns) {
                CampaignFeature()
            }

            Scope(state: \.more, action: \.more) {
                MoreFeature()
            }

            Reduce(core)
                .ifLet(\.$persistenceFailure, action: \.persistenceFailure) {
                    PersistenceFailureFeature()
                }
                .ifLet(\.dashboard, action: \.dashboard) {
                    DashboardElement()
                }
                .ifLet(\.insights, action: \.insights) {
                    InsightsElement()
                }
        }
        .onChange(of: \.orders.orders) { _, state in
            let orders = state.orders.orders
            state.campaigns.$orders.withLock {
                $0 = orders
            }
            return .none
        }
        .onChange(of: \.campaigns.campaigns) { _, state in
            state.orders.$campaigns.withLock {
                $0 = state.campaigns.campaigns
            }
            return .none
        }
        .onChange(of: \.preferences) { _, state in
            state.appLock.isBiometricUnlockEnabled = state.preferences.isBiometricUnlockEnabled
            state.orders.defaultCurrency = state.preferences.defaultCurrency
            state.orders.aiSummarySettings = OrderAISummarySettings(
                isEnabled: state.preferences.isAISummaryEnabled,
                provider: state.preferences.aiSummaryProvider,
                model: state.preferences.aiSummaryModel
            )
            return .none
        }
        .onChange(of: \.launch.gate) { _, state in
            guard state.launch.gate == .ready else {
                // 共用資料庫可能還沒開或正在更新，不留著讀它的 Store
                state.dashboard = nil
                state.insights = nil
                return .none
            }
            makeMissingTabStores(state: &state)
            return .none
        }
        .onChange(of: \.sharedStores) { previous, state in
            return .finishSharedStores(previous.removed(comparedTo: state.sharedStores))
        }
    }
}

// MARK: - Nested Types

extension RootFeature {

    /// 總覽頁的元素
    typealias DashboardElement = SharedStoreElementFeature<
        DashboardViewState,
        any SharedPresentation.dashboard.DashboardIntent,
        DashboardViewOutput
    >

    /// 分析頁的元素
    typealias InsightsElement = SharedStoreElementFeature<
        InsightsViewState,
        any SharedPresentation.insights.InsightsIntent,
        InsightsViewOutput
    >
}

// MARK: - Internal Method

extension RootFeature {

    /// 把總覽頁的輸出轉成根層事件，收到 `.delegate` 與移除元素時補送都經過這裡
    ///
    /// - Parameter output: 總覽頁共用 Store 的輸出
    /// - Returns: 根層事件
    static func action(forDashboard output: DashboardViewOutput) -> Action {
        .dashboardOutput(output)
    }

    /// 把分析頁的輸出轉成根層事件，收到 `.delegate` 與移除元素時補送都經過這裡
    ///
    /// - Parameter output: 分析頁共用 Store 的輸出
    /// - Returns: 根層事件
    static func action(forInsights output: InsightsViewOutput) -> Action {
        .insightsOutput(output)
    }
}

// MARK: - Private Method

private extension RootFeature {

    /// 以根功能的現在時間與行事曆建立的共用導覽操作
    var navigation: RootNavigationOperations {
        RootNavigationOperations(referenceDate: date.now, calendar: calendar)
    }

    /// 依收到的事件更新 App 根層狀態，並回傳要執行的 Effect
    ///
    /// - Parameters:
    ///   - state: 目前的根層狀態，直接就地修改
    ///   - action: 這次收到的根層事件
    /// - Returns: 接下來要執行的 Effect，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .view(.launchGateAppeared):
            return .send(.launch(.preparationRequested))

        case .view(.task):
            // 主內容還不能出現時，兩個資料庫可能正在更新或不能使用
            guard state.launch.gate == .ready, state.persistenceFailure == nil else {
                return .none
            }

            // 一開始就是 `ready` 時關卡沒有改變過，在這裡建立
            makeMissingTabStores(state: &state)

            return .merge(
                .send(.campaigns(.loadRequested)),
                .send(.more(.catalogLoadRequested)),
                .send(.launch(.loadRequested))
            )

        case .view(.tabSelected(let tab)):
            state.selectedTab = tab
            return .none

        case .appLock(.delegate(.didBecomeActive)):
            navigation.refreshDateContexts(state: &state)
            return .send(.launch(.dailyComparisonRequested))

        case .appLock(.unlockResponse(let result)):
            let isUnlocked = result == .success
            // 之前沒有通過，之後自動驗證成功時，畫面的說明也要清除
            let shouldClearFailure = isUnlocked && state.launch.block?.hasFailedUnlock == true
            guard state.launch.requestAwaitingUnlock != nil || shouldClearFailure else {
                return .none
            }
            return .send(.launch(.unlockFinished(isUnlocked: isUnlocked)))

        case .appLock:
            return .none

        case .campaigns(.delegate(.campaignDeleted(let name))):
            return .send(.orders(.rootRequest(.cascade(.campaignDeleted(name)))))

        case .campaigns(.delegate(.campaignRenamed(let from, let to))):
            return .send(.orders(.rootRequest(.cascade(.campaignRenamed(from: from, to: to)))))

        case .campaigns(.delegate(.receiptStatusToggled(let orderID, let status))):
            return .send(.orders(.rootRequest(.receiptStatusChange(id: orderID, status: status))))

        case .campaigns:
            return .none

        case .dashboard(.delegate(let output)):
            return .send(Self.action(forDashboard: output))

        case .insights(.delegate(let output)):
            return .send(Self.action(forInsights: output))

        case .dashboardOutput(.refreshRequested), .insightsOutput(.refreshRequested),
                .orders(.delegate(.loadRequested)):
            return .send(.more(.catalogLoadRequested))

        case .dashboardOutput(.navigate(let destination)),
                .insightsOutput(.navigate(let destination)),
                .more(.delegate(.navigationRequested(let destination))):
            return navigate(to: destination, state: &state)

        case .launch(.delegate(.significantTimeChanged)):
            navigation.refreshDateContexts(state: &state)
            return .none

        case .launch(.delegate(.ledgerChanged(let sequence))):
            // 三個載入功能各自判斷要不要重新讀取
            return .merge(
                .send(.orders(.rootRequest(.refresh(sequence: sequence)))),
                .send(.campaigns(.refreshRequested(sequence: sequence))),
                .send(.more(.catalogRefreshRequested(sequence: sequence)))
            )

        case .launch(.gateChanged(.legacyStoreUnavailable)):
            state.persistenceFailure = PersistenceFailureFeature.State()
            return .none

        case .launch(.delegate(.legacyStoreRecoveryRequested)):
            state.persistenceFailure = PersistenceFailureFeature.State(
                destination: .recoveryConfirmation()
            )
            return .none

        case .persistenceFailure(.presented(.delegate(.recoveryCancelled)))
                where state.launch.block != nil:
            // 從資料遷移的阻擋畫面進來時，取消之後回到原本的選擇
            state.persistenceFailure = nil
            return .none

        case .launch(.delegate(.unlockRequired)):
            guard state.appLock.isLocked else {
                return .send(.launch(.unlockFinished(isUnlocked: true)))
            }
            // 已經在驗證時等那一次的結果，不再要求一次
            return state.appLock.isUnlocking ? .none : .send(.appLock(.unlockRequested))

        case .launch:
            return .none

        case .more(.delegate(.catalogLoadFinished)):
            return .send(.orders(.rootRequest(.load)))

        case .more(.delegate(.optionAdditionCompleted(let request, let isStored))):
            return .send(
                .orders(.rootRequest(.optionAdditionCompleted(request, isStored: isStored)))
            )

        case .more(.delegate(.lookupItemRenamed(let kind, let rename))):
            return .send(
                .orders(.rootRequest(.cascade(.lookupItemRenamed(kind: kind, rename: rename))))
            )

        case .more(.delegate(.paymentMethodEdited(let plan))):
            // 轉送已正規化的訂單，不重算付款方式旗標，也不重複落盤
            return .send(.orders(.rootRequest(.storedOrdersApply(plan.affectedOrders))))

        case .more(.delegate(.feeItemOrdersRewritten(let orders))):
            // 轉送交易回傳已合成同名費用的訂單，不重做費用合成規則，也不重複落盤
            return .send(.orders(.rootRequest(.storedOrdersApply(orders))))

        case .more(.delegate(.preferencesChanged(let snapshot))):
            state.preferences = snapshot
            return .none

        case .more:
            return .none

        case .orders(.delegate(.optionAddRequested(let request))):
            return .send(.more(.optionAdditionRequested(request)))

        case .orders(.delegate(.aiSettingsRequested)):
            state.selectedTab = .more
            return .send(.more(.settingsRequested))

        case .orders:
            return .none

        case .persistenceFailure:
            return .none
        }
    }

    /// 建立還沒有的常駐分頁 Store，已經建立的不重建
    ///
    /// - Parameter state: 目前的根層狀態，直接就地修改
    func makeMissingTabStores(state: inout State) {
        if state.dashboard == nil {
            state.dashboard = DashboardElement.State(handle: dashboardStoreFactory.make())
        }
        if state.insights == nil {
            state.insights = InsightsElement.State(handle: insightsStoreFactory.make())
        }
    }

    /// 前往共用畫面要求的目的地
    ///
    /// 逐一列出每個種類，新增目的地時編譯器要求在此決定
    ///
    /// - Parameters:
    ///   - destination: 要前往的目的地
    ///   - state: 目前的根層狀態，直接就地修改
    /// - Returns: 還要由子功能完成的部分，沒有就回 `.none`
    func navigate(to destination: AppDestination, state: inout State) -> Effect<Action> {
        switch destination {
        case .ordersOfCustomer(let customerName):
            navigation.showOrders(customer: customerName, state: &state)
            return .none

        case .migrationStatus:
            // 狀態頁的入口在設定頁
            state.selectedTab = .more
            return .send(.more(.settingsRequested))

        case .campaignNamed(let campaignName):
            navigation.showCampaign(named: campaignName, state: &state)
            return .none

        case .newOrder:
            // `OrdersView` 必須先進入畫面階層，才能掛上它持有的新訂單 sheet
            state.selectedTab = .orders
            state.orders.presentNewOrder(id: uuid(), now: date.now, calendar: calendar)
            return .none

        case .allOrders:
            state.selectedTab = .orders
            return .none

        case .ordersOfCategory(let categoryName):
            navigation.showOrders(category: categoryName, state: &state)
            return .none
        }
    }
}
