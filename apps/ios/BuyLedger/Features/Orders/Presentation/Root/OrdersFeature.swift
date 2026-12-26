//
//  OrdersFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import ComposableArchitecture
import Foundation

/// 訂單容器，持有共用訂單與各子 Feature，依事件轉送請求並套用寫入結果
@Reducer
struct OrdersFeature {

    // MARK: - State

    /// 管理訂單清單載入、篩選、批次勾選與呈現所需的狀態
    @ObservableState
    struct State: Equatable {

        /// 目前載入的訂單
        @Shared var orders: [LedgerOrder]

        /// 訂單清單的篩選、搜尋與批次勾選
        var list: OrderListFeature.State

        /// 主檔端維護的五種主檔目錄，訂單容器只讀取
        @SharedReader(.lookupCatalog) var lookupCatalog: LookupCatalog

        /// 啟動時載入的共用幣別清單，表單建立時只讀取現有值
        @SharedReader(.currencyCodes) var currencyCodes: [CurrencyCode]

        /// 新訂單的預設幣別投影，只由 Root 在初始化與偏好變更時寫入
        var defaultCurrency: CurrencyCode = .twd

        /// Root 同步的 AI 摘要開關、供應商與模型，容器只讀取
        var aiSummarySettings: OrderAISummarySettings = OrderAISummarySettings(
            isEnabled: SettingsSnapshot.default.isAISummaryEnabled,
            provider: SettingsSnapshot.default.aiSummaryProvider,
            model: SettingsSnapshot.default.aiSummaryModel
        )

        /// 由 Root 同步的開團投影，清單共用唯讀引用，表單選項只讀取
        @Shared(value: []) var campaigns: [Campaign]

        /// 訂單與主檔的載入子 Feature
        var load: OrdersLoadFeature.State

        /// 訂單持久化與成功後共用資料更新的子 Feature
        var writes: OrderWritesFeature.State

        /// 表單、alert 與一次性通知的呈現子 Feature
        var presentation = OrdersPresentationFeature.State()

        /// 等訂單的寫入回應之後才繼續的請求，只保留最後一個；詳情改變或從其他畫面帶著篩選回來時放棄
        var pendingRequest: OrdersPendingRequest?

        /// iPhone 與 iPad 共用詳情路徑的導覽子 Feature
        var detail: OrdersDetailNavigationFeature.State

        /// 由詳情 `path` 投影出的目前訂單識別值
        var selectedOrderID: LedgerOrder.ID? {
            detail.path.last?.detail?.orderID
        }

        /// 目前詳情是否已被清單篩選排除
        var isDetailExcludedByFilter: Bool {
            guard let selectedOrderID else {
                return false
            }
            return !list.filteredOrders.contains { $0.id == selectedOrderID }
        }

        /// 供 Root 與容器畫面讀取的載入投影
        var loadState: OrdersLoadState {
            list.loadState
        }

        /// 以訂單初值建立容器持有的無鍵共享引用
        ///
        /// - Parameter orders: 初始訂單，預設為空清單
        init(orders: [LedgerOrder] = []) {
            let sharedOrders = Shared<[LedgerOrder]>(value: orders)
            self._orders = sharedOrders
            self.writes = OrderWritesFeature.State(orders: sharedOrders)
            let load = OrdersLoadFeature.State(orders: sharedOrders)
            self.load = load
            self.list = OrderListFeature.State(
                orders: SharedReader(sharedOrders),
                campaigns: SharedReader(_campaigns),
                hasLoaded: SharedReader(load.$hasLoaded),
                errorMessage: SharedReader(load.$errorMessage)
            )
            self.detail = OrdersDetailNavigationFeature.State(orders: SharedReader(sharedOrders))
        }

        /// 套用跨功能篩選後保留命中詳情或清空失配路徑
        ///
        /// - Parameters:
        ///   - searchText: 客戶名稱搜尋；類別導覽時為空
        ///   - category: 精準類別；客戶導覽時為 `nil`
        ///   - now: 導覽時的現在時間
        ///   - calendar: 篩選使用的行事曆
        mutating func applyFilterNavigation(
            searchText: String,
            category: String?,
            now: Date,
            calendar: Calendar
        ) {
            // 使用者已經要看別的內容，等到寫入回應才開啟的表單會蓋住它
            pendingRequest = nil
            // 日期脈絡與新篩選都套用後才檢查，避免以舊篩選清掉新篩選仍命中的詳情
            list.refreshDateContext(OrderDateContext(now: now, calendar: calendar))
            list.applyFilterNavigation(searchText: searchText, category: category)
            reconcileDetailPathWithFilteredOrders()
        }

        /// 刷新清單的日期脈絡，並清除因這次刷新才被日期篩選排除的詳情，供 Root 的前景與重大時間變更共用
        ///
        /// - Parameters:
        ///   - now: 新的現在時間
        ///   - calendar: 新的行事曆與時區
        /// - Note: 刷新前已被排除的詳情 (如狀態改成篩選外) 維持原樣，回到前景不清空
        mutating func refreshDateContext(now: Date, calendar: Calendar) {
            let isDetailAlreadyExcluded = isDetailExcludedByFilter
            list.refreshDateContext(OrderDateContext(now: now, calendar: calendar))
            guard !isDetailAlreadyExcluded else {
                return
            }
            reconcileDetailPathWithFilteredOrders()
        }

        /// 清除目前清單篩選排除的詳情，保留仍符合條件的路徑元素
        mutating func reconcileDetailPathWithFilteredOrders() {
            guard isDetailExcludedByFilter else {
                return
            }
            detail.clearDetail()
            pendingRequest = nil
        }

        /// 建立並呈現新訂單表單，供訂單分頁與首頁共用
        ///
        /// - Parameters:
        ///   - id: 表單識別值
        ///   - now: 新訂單日期與評估開團結單日的現在時間
        ///   - calendar: 建立表單時的注入行事曆
        mutating func presentNewOrder(id: UUID, now: Date, calendar: Calendar) {
            let edit = OrderEditFeature.State(
                id: id,
                options: makeEditOptions(now: now, calendar: calendar),
                currentDate: now,
                defaultCurrency: defaultCurrency
            )
            pendingRequest = nil
            presentation.present(.edit(edit))
        }

        /// 以唯讀快照建立所有表單入口共用的選項
        ///
        /// - Parameters:
        ///   - now: 評估開團結單日的現在時間
        ///   - calendar: 結單日與完整時間使用的行事曆
        /// - Returns: 可選主檔、進行中開團、幣別、費用項目與訂單來源設定、行事曆
        func makeEditOptions(now: Date, calendar: Calendar) -> OrderEditOptions {
            let campaignNames = campaigns
                .map { $0.evaluatingAutoClose(asOf: now, calendar: calendar) }
                .filter { $0.status == .ongoing }
                .map(\.name)
            return OrderEditOptions(
                orderSources: names(
                    master: lookupCatalog.orderSources,
                    used: orders.map(\.orderSource)
                ),
                categories: list.availableCategories,
                paymentMethods: list.availablePaymentMethods,
                reconciliationStatuses: names(
                    master: lookupCatalog.reconciliationStatuses,
                    used: orders.map(\.reconciliationStatus)
                ),
                campaigns: campaignNames,
                currencyCodes: currencyCodes.isEmpty ? CurrencyCode.defaults : currencyCodes,
                feeItems: lookupCatalog.feeItems,
                orderSourceInfos: lookupCatalog.orderSourceInfos,
                calendar: calendar
            )
        }

        /// 建立表單或合併候選時才需要解析目前時間與行事曆，純轉送的請求不需要
        ///
        /// - Parameter request: 清單或詳情的操作請求
        /// - Returns: 是否應由 reducer 解析目前時間與行事曆
        func requiresDateContext(_ request: OrderRequest) -> Bool {
            if requiresFormID(request) {
                return true
            }
            if case .merge(let id) = request, list.dateContext == nil {
                return orders.contains {
                    $0.id == id && OrderStatusRules.canMerge(status: $0.status)
                }
            }
            return false
        }

        /// 新增與有效編輯需要消耗表單識別值，合併與其餘請求不需要
        ///
        /// - Parameter request: 清單或詳情的操作請求
        /// - Returns: 是否應由 reducer 解析新的表單識別值
        func requiresFormID(_ request: OrderRequest) -> Bool {
            switch request {
            case .create:
                return true

            case .edit(let id):
                return orders.contains { $0.id == id }

            case .merge, .delete, .batchStatusChange, .changeStatus, .aiSummary:
                return false
            }
        }

        /// 依共用請求與資料快照決定要呈現的表單或要轉送的寫入
        ///
        /// - Parameters:
        ///   - request: 清單或詳情的操作請求
        ///   - context: reducer 解析後的目前時間與行事曆
        ///   - formID: 編輯或新增表單的識別值；其餘請求為 `nil`
        /// - Returns: 容器應套用的結果
        func requestOutcome(
            for request: OrderRequest,
            context: OrderDateContext?,
            formID: UUID?
        ) -> OrdersRequestOutcome {
            switch OrderRequestPlan.fulfill(request, orders: orders) {
            case .none:
                return .none

            case .edit(let original):
                guard let formID, let context else {
                    return .none
                }
                let options = makeEditOptions(now: context.now, calendar: context.calendar)
                return .present(
                    .edit(
                        OrderEditFeature.State(
                            original: original,
                            id: formID,
                            options: options,
                            currentDate: context.now,
                            defaultCurrency: defaultCurrency
                        )
                    )
                )

            case .merge(let primary):
                guard let dateContext = list.dateContext ?? context else {
                    return .none
                }
                return .present(
                    .merge(
                        OrderMergeFeature.State(
                            primary: primary,
                            orders: orders,
                            dateContext: dateContext
                        )
                    )
                )

            case .present(let destination):
                return .present(destination)

            case .write(let action):
                return .write(action)

            case .aiSummary:
                guard aiSummarySettings.isEnabled else {
                    return .present(.aiDisabled())
                }
                return .presentAISummary(
                    AISummaryStoreFactory.Request(
                        prompt: summaryPrompt(),
                        provider: aiSummarySettings.provider,
                        model: aiSummarySettings.model
                    )
                )
            }
        }

        /// 判斷請求要不要等寫入回應；回應之前的內容已經過期，以它編輯或合併會和剛才的修改衝突
        ///
        /// - Parameter request: 清單或詳情的操作請求
        /// - Returns: 要先記下的請求，可以立刻執行時為 `nil`
        func requestAwaitingWrites(for request: OrderRequest) -> OrdersPendingRequest? {
            switch request {
            case .edit(let id):
                return writes.hasPendingWrite(of: id) ? .edit(id) : nil

            case .merge(let id):
                // 候選可能是任何一筆訂單，照片也在選擇之後讀取
                return writes.hasPendingWrites ? .merge(id) : nil

            case .aiSummary, .batchStatusChange, .changeStatus, .create, .delete:
                return nil
            }
        }

        /// 取得計算合併草稿要用的兩筆訂單，主訂單在前
        ///
        /// 優先使用目前的內容；已不存在或已不能合併時沿用候選清單的內容，存檔時會因為來源已經改過而被拒絕
        ///
        /// - Parameters:
        ///   - primary: 候選清單上的主訂單
        ///   - secondary: 候選清單上的副訂單
        /// - Returns: 主訂單與副訂單
        func mergeSources(
            primary: LedgerOrder,
            secondary: LedgerOrder
        ) -> (primary: LedgerOrder, secondary: LedgerOrder) {
            guard let latestPrimary = orders.first(where: { $0.id == primary.id }),
                  let latestSecondary = orders.first(where: { $0.id == secondary.id }),
                  OrderStatusRules.canMerge(status: latestPrimary.status),
                  OrderStatusRules.canMerge(latestSecondary, into: latestPrimary) else {
                return (primary, secondary)
            }
            return (latestPrimary, latestSecondary)
        }

        /// 依寫入委派計算詳情移除、表單收尾與失敗通知
        ///
        /// - Parameter result: 寫入子層已完成的結果
        /// - Returns: 容器應套用的各子層變更
        /// - Note: 存檔與合併不自動開啟詳情；此方法只回傳結果，不修改狀態
        func writeOutcome(for result: OrderWritesFeature.Action.Delegate) -> OrdersWriteOutcome {
            var outcome = OrdersWriteOutcome()
            switch result {
            case .saved:
                break

            case .merged(let id):
                outcome.detailPopIDs = orders.first { $0.id == id }?.mergedSourceIDs ?? []

            case .deleted(let id):
                outcome.detailPopIDs = [id]
                outcome.closesEditOf = id

            case .failed(let failure):
                switch failure {
                case .merge, .conflict:
                    outcome.shouldPopUnavailableDetails = true

                case .save, .status, .batchStatus, .receipt, .delete, .option,
                    .mergedStatusRejected:
                    break
                }
                outcome.notice = OrdersPresentationFeature.writeFailureNotice(
                    TextState(failure.message)
                )
            }
            return outcome
        }

        /// 合併主檔名稱與訂單中非空的使用值
        ///
        /// - Parameters:
        ///   - master: 主檔名稱
        ///   - used: 訂單已使用的名稱
        /// - Returns: 去重後依語言排序的名稱
        private func names(master: [String], used: [String]) -> [String] {
            let normalized = used
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            var merged = Set(master)
            merged.formUnion(normalized)
            return merged.sorted { lhs, rhs in
                lhs.localizedStandardCompare(rhs) == .orderedAscending
            }
        }

        /// 組出指示模型以正體中文總結目前列表商品明細的完整提示
        ///
        /// - Returns: 保留原有文字與空行的提示
        private func summaryPrompt() -> String {
            let categoryNames = list.selectedCategories.sorted { lhs, rhs in
                lhs.localizedStandardCompare(rhs) == .orderedAscending
            }
            let categoryScope: String
            if categoryNames.isEmpty {
                categoryScope = "(涵蓋目前列表所有類別)"
            } else {
                categoryScope = "(已篩選類別：\(categoryNames.joined(separator: "、")))"
            }
            return """
                你是個人代購 App 的分析助理。以下是目前訂單列表的商品明細\(categoryScope)，每行格式為「- [類別] 商品名稱 x數量 @ 單價 幣別」：

                \(itemsDigest(orders: list.filteredOrders))

                請用正體中文、以 Markdown 格式總結這些商品明細，內容包含：
                - 一個 `##` 層級的標題
                - 各品項的品名以及購買的總數量 (如果品名有編號的話，請照編號排序；如果沒有編號的話，請照字母順序排序)

                請以條列與粗體強調重點，全文控制在約 200–300 字。只根據上面提供的資料作答，不要杜撰未出現的商品、數字或結論。
                """
        }

        /// 整理前二百個品項，保留原有格式與空明細提示
        ///
        /// - Parameter orders: 已套用篩選的訂單
        /// - Returns: 給模型的商品明細文字
        private func itemsDigest(orders: [LedgerOrder]) -> String {
            let maxItems = 200
            var lines: [String] = []

            outer: for order in orders {
                let categoryNames = order.categories
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                let categoryTag = categoryNames.isEmpty
                    ? "未分類" : categoryNames.joined(separator: "、")
                let currency = order.currency.rawValue
                for item in order.items {
                    let trimmedName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    let name = trimmedName.isEmpty ? "未命名商品" : trimmedName
                    lines.append(
                        "- [\(categoryTag)] \(name) x\(item.quantity) @ \(item.unitPrice) \(currency)"
                    )
                    if lines.count >= maxItems {
                        break outer
                    }
                }
            }

            guard !lines.isEmpty else {
                return "(目前列表沒有任何商品明細)"
            }

            var digest = lines.joined(separator: "\n")
            let totalItems = orders.reduce(0) { count, order in
                count + order.items.count
            }
            if totalItems > lines.count {
                digest += "\n…(其餘 \(totalItems - lines.count) 個品項未列出)"
            }
            return digest
        }
    }

    // MARK: - Action

    /// 訂單功能可處理的事件
    enum Action: BindableAction {

        /// SwiftUI 雙向繫結事件
        ///
        /// - Parameter action: 由 `State` 的雙向繫結產生的事件
        case binding(BindingAction<State>)

        /// 轉發容器畫面發生的使用者事件
        ///
        /// - Parameter action: 分欄選取或 sheet 關閉完成事件
        case view(View)

        /// 交由父層處理的跨功能意圖
        ///
        /// - Parameter action: 訂單功能送出的委派
        case delegate(Delegate)

        /// 詳情導覽子 Feature 的路徑事件
        ///
        /// - Parameter action: 共用詳情 `path` 的導覽事件
        case detail(OrdersDetailNavigationFeature.Action)

        /// 清單篩選條件變更後延後檢查目前詳情
        case filterConditionsChanged

        /// 清單子 Feature 的互動與委派
        ///
        /// - Parameter action: 清單事件
        case list(OrderListFeature.Action)

        /// 訂單載入子 Feature 的請求、回應與失敗委派
        ///
        /// - Parameter action: 載入子層的事件
        case load(OrdersLoadFeature.Action)

        /// 呈現子 Feature 的表單、alert 與通知事件
        ///
        /// - Parameter action: 目的地內部事件、委派或一次性通知
        case presentation(OrdersPresentationFeature.Action)

        /// 父層要求載入訂單或套用跨功能資料變更，由對應子 Feature 處理
        ///
        /// - Parameter request: 根功能送進訂單容器的請求
        case rootRequest(OrdersRootRequest)

        /// 訂單寫入子 Feature 的請求、回應與委派
        ///
        /// - Parameter action: 寫入子層事件
        case writes(OrderWritesFeature.Action)

        /// 容器畫面的使用者事件
        @CasePathable
        enum View {

            /// 原生分欄清單的選取變更；選取值只投影到詳情 `path`
            ///
            /// - Parameter orderID: 目前選取訂單；`nil` 表示原生返回根清單
            case detailSelectionChanged(LedgerOrder.ID?)

            /// 任一表單 sheet 的關閉動畫已完成
            case formSheetDismissed
        }

        /// 訂單功能交給父層的導覽意圖
        @CasePathable
        enum Delegate: Equatable {

            /// 要求開啟設定頁以啟用 AI 商品明細總結
            case aiSettingsRequested

            /// 請根功能將新增選項交給主檔端寫入
            ///
            /// - Parameter request: 保留表單識別值的新增請求
            case optionAddRequested(LookupAdditionRequest)

            /// 訂單分頁要求載入，由根功能先確認主檔目錄
            case loadRequested
        }
    }

    // MARK: - Dependencies

    /// 用於新訂單編號，以及新增、有效編輯與合併確認表單的識別值，方便在測試中注入固定值
    @Dependency(\.uuid) private var uuid

    /// 用於篩選、開團結單判斷、合併、AI 摘要提示詞與建立訂單的日期來源
    @Dependency(\.date) private var date

    /// 用於訂單日期篩選與開團結單判斷的行事曆
    @Dependency(\.calendar) private var calendar

    /// 寫入回應後重新讀取訂單時，讀取目前的變更序號
    @Dependency(\.ledgerChangeClient) private var ledgerChangeClient

    /// 呈現 AI 摘要時建立它的共用 Store
    @Dependency(\.aiSummaryStoreFactory) private var aiSummaryStoreFactory

    // MARK: - Body

    /// reducer 的骨架，只負責組合子層，容器自己的邏輯在 `core(state:action:)`
    var body: some ReducerOf<Self> {
        BindingReducer()

        Scope(state: \.list, action: \.list) {
            OrderListFeature()
        }
        .onChange(of: \.list.filterConditions) { _, state in
            // 搜尋欄可能在畫面更新中送出變更，延後清空 `path` 避免畫面讀到舊訂單
            guard state.isDetailExcludedByFilter else {
                return .none
            }
            return .run {
                await $0(.filterConditionsChanged)
            }
        }

        Scope(state: \.load, action: \.load) {
            OrdersLoadFeature()
        }

        Scope(state: \.writes, action: \.writes) {
            OrderWritesFeature()
        }

        Scope(state: \.presentation, action: \.presentation) {
            OrdersPresentationFeature()
        }

        Scope(state: \.detail, action: \.detail) {
            OrdersDetailNavigationFeature()
        }

        Reduce(core)
            .onChange(of: \.selectedOrderID) { _, state in
                // 換到別筆或離開詳情之後，等到寫入回應才開啟的表單會蓋住使用者正在看的內容
                state.pendingRequest = nil
                return .none
            }
    }
}

// MARK: - Private Method

private extension OrdersFeature {

    /// 依收到的 Action 轉送子層請求、套用呈現與寫入結果，並回傳要執行的 Effect
    ///
    /// - Parameters:
    ///   - state: 容器目前的狀態，直接就地修改
    ///   - action: 使用者、子 Feature 或父層事件
    /// - Returns: 子層請求或父層委派，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .binding:
            return .none

        case .view(.detailSelectionChanged(let orderID)):
            if let orderID {
                state.detail.showDetail(orderID: orderID)
            } else {
                state.detail.clearDetail()
            }
            return .none

        case .view(.formSheetDismissed):
            state.presentation.finishFormClosing()
            return .none

        case .delegate:
            return .none

        case .detail(.path(.element(_, .detail(.delegate(.requested(let request)))))):
            return fulfill(request, state: &state)

        case .detail:
            return .none

        case .filterConditionsChanged:
            state.reconcileDetailPathWithFilteredOrders()
            return .none

        case .list(.delegate(.loadRequested)):
            return .send(.delegate(.loadRequested))

        case .list(.delegate(.requested(let request))):
            return fulfill(request, state: &state)

        case .list:
            return .none

        case .load(.delegate(.contentApplied)):
            state.detail.applyLoadedOrders()
            return .none

        case .load:
            return .none

        case .presentation(let action):
            return forwardPresentation(action, state: &state)

        case .rootRequest(.load):
            return .send(.load(.loadRequested))

        case .rootRequest(.refresh(let sequence)):
            return .send(.load(.refreshRequested(sequence: sequence)))

        case .rootRequest(.cascade(let request)):
            return .send(.writes(.cascadeRequested(request)))

        case .rootRequest(.receiptStatusChange(let id, let status)):
            return .send(.writes(.receiptToggleRequested(id: id, status: status)))

        case .rootRequest(.storedOrdersApply(let orders)):
            return .send(.writes(.storedOrdersApplyRequested(orders)))

        case .rootRequest(.optionAdditionCompleted(let request, let isStored)):
            // 先取出目錄再改呈現狀態，避免同時存取容器狀態
            let catalog = state.lookupCatalog
            return state.presentation
                .applyOptionAddition(request, isStored: isStored, catalog: catalog)
                .map(Action.presentation)

        case .writes(.delegate(let result)):
            let outcome = state.writeOutcome(for: result)
            state.detail.apply(outcome)
            state.presentation.apply(outcome)
            if let notice = outcome.notice {
                return .send(.presentation(.noticeRequested(notice)))
            }
            return .none

        case .writes(let action):
            return .merge(
                refreshAfterWrite(action, state: &state),
                resumePendingRequest(state: &state)
            )
        }
    }

    /// 寫入回應套用的同一次更新取消較舊的讀取並重新讀取；合併等待回應期間暫停重新讀取
    ///
    /// - Parameters:
    ///   - action: 寫入子層已經處理完的事件
    ///   - state: 容器目前的狀態，直接就地修改
    /// - Returns: 重新讀取訂單的 Effect，不是寫入回應或要稍後再讀時為 `.none`
    func refreshAfterWrite(
        _ action: OrderWritesFeature.Action,
        state: inout State
    ) -> Effect<Action> {
        state.load.refreshGate.isHoldingRefreshes = state.writes.pendingMergeCount > 0
        switch action {
        case .batchStatusResponse, .deleteResponse, .mergeResponse, .receiptResponse,
            .saveResponse, .statusResponse:
            return OrdersLoadFeature()
                .restartRefresh(
                    sequence: ledgerChangeClient.currentSequence(),
                    state: &state.load
                )
                .map(Action.load)

        case .delegate, .batchStatusChangeRequested, .cascadeRequested, .deleteRequested,
            .receiptToggleRequested, .saveRequested, .statusChangeRequested,
            .storedOrdersApplyRequested:
            return .none
        }
    }

    /// 依共用請求解析表單識別值與時間，再套用呈現、詳情推入或寫入轉送
    ///
    /// - Parameters:
    ///   - request: 清單或詳情的操作請求
    ///   - state: 容器目前的狀態，直接就地修改
    /// - Returns: 轉給寫入子層的請求，其餘套用在狀態內時回傳 `.none`
    func fulfill(_ request: OrderRequest, state: inout State) -> Effect<Action> {
        if let pendingRequest = state.requestAwaitingWrites(for: request) {
            state.pendingRequest = pendingRequest
            return .none
        }
        let formID = state.requiresFormID(request) ? uuid() : nil
        let context = state.requiresDateContext(request)
            ? OrderDateContext(now: date.now, calendar: calendar) : nil
        let outcome = state.requestOutcome(for: request, context: context, formID: formID)
        switch outcome {
        case .none:
            return .none

        case .present(let destination):
            state.pendingRequest = nil
            state.presentation.present(destination)
            return .none

        case .presentAISummary(let request):
            state.pendingRequest = nil
            state.presentation.present(
                .aiSummary(
                    OrdersPresentationFeature.AISummaryElement.State(
                        handle: aiSummaryStoreFactory.make(request)
                    )
                )
            )
            return .none

        case .write(let action):
            return .send(.writes(action))
        }
    }

    /// 要等的寫入都回應之後，繼續先前記下的請求；已經有其他呈現或訂單已經刪除時放棄
    ///
    /// - Parameter state: 容器目前的狀態，直接就地修改
    /// - Returns: 開始合併時的轉場事件，其餘情況回傳 `.none`
    func resumePendingRequest(state: inout State) -> Effect<Action> {
        let request: OrderRequest
        switch state.pendingRequest {
        case .none:
            return .none

        case .edit(let id):
            request = .edit(id)

        case .merge(let id):
            request = .merge(id)
        }
        guard state.requestAwaitingWrites(for: request) == nil else {
            return .none
        }
        state.pendingRequest = nil
        guard state.presentation.isIdle, state.list.destination == nil else {
            return .none
        }
        return fulfill(request, state: &state)
    }

    /// 計算合併後的訂單並開始轉場
    ///
    /// - Parameters:
    ///   - primary: 候選清單上的主訂單
    ///   - secondary: 候選清單上的副訂單
    ///   - keptPhotos: 保留的照片資料
    ///   - state: 容器目前的狀態
    /// - Returns: 帶著合併結果與來源訂單的轉場事件
    func startMerge(
        primary: LedgerOrder,
        secondary: LedgerOrder,
        keptPhotos: [Data],
        state: State
    ) -> Effect<Action> {
        let sources = state.mergeSources(primary: primary, secondary: secondary)
        let paymentMethods = state.list.availablePaymentMethods
        let cardlessNames = Set(paymentMethods.filter(\.isCardless).map(\.name))
        let merged = sources.primary.merged(with: sources.secondary, now: date.now) {
            cardlessNames.contains($0)
        }
        return .send(
            .presentation(
                .mergeCandidateCompleted(
                    merged: merged,
                    sources: [sources.primary, sources.secondary],
                    keptPhotos: keptPhotos
                )
            )
        )
    }

    /// 轉送呈現子層的委派，合併候選與確認表單的草稿在容器計算
    ///
    /// - Parameters:
    ///   - action: 呈現子層送出的事件
    ///   - state: 容器目前的狀態，直接就地修改
    /// - Returns: 寫入子層或父層的請求，沒有就回傳 `.none`
    func forwardPresentation(
        _ action: OrdersPresentationFeature.Action,
        state: inout State
    ) -> Effect<Action> {
        switch action {
        case .delegate(.saveRequested(let edit)):
            return .send(.writes(.saveRequested(edit)))

        case .delegate(.optionAddRequested(let request)):
            return .send(.delegate(.optionAddRequested(request)))

        case .delegate(.deleteConfirmed(let id)):
            return .send(.writes(.deleteRequested(id)))

        case .delegate(.aiSettingsRequested):
            return .send(.delegate(.aiSettingsRequested))

        case .delegate(.mergeCandidatesCompleted(let primary, let secondary, let photos)):
            return startMerge(
                primary: primary,
                secondary: secondary,
                keptPhotos: photos,
                state: state
            )

        case .delegate(.mergeConfirmationDue(let merged, let sources, let keptPhotos)):
            let context = OrderDateContext(now: date.now, calendar: calendar)
            let edit = OrderEditFeature.State(
                id: uuid(),
                options: state.makeEditOptions(now: context.now, calendar: context.calendar),
                currentDate: context.now,
                defaultCurrency: state.defaultCurrency,
                prefill: OrderEditFeature.State.Prefill(
                    draft: OrderDraft(original: merged, currentDate: context.now),
                    mergeSources: sources,
                    keptPhotos: keptPhotos
                )
            )
            let confirmation = OrdersPresentationFeature.Destination.State.edit(edit)
            state.presentation.presentMergeConfirmation(confirmation)
            return .none

        case .aiSummaryCloseRequested, .destination, .mergeCandidateCompleted, .notice,
            .noticeRequested:
            return .none
        }
    }
}
