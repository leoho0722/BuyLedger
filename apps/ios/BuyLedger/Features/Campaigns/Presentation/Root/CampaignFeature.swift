//
//  CampaignFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/30.
//

import BuyLedgerSharedPresentation
import ComposableArchitecture
import OSLog

/// 開團分頁的路由：持有清單、詳情與表單的共用 Store 元素，處理導覽、表單呈現與提醒要求的轉送
@Reducer
struct CampaignFeature {

    // MARK: - State

    /// 三種共用 Store 元素與跨詳情保留的篩選
    @ObservableState
    struct State: Equatable {

        /// 開團清單的共用 Store 元素，只在關卡是 `ready` 時存在，由根功能建立
        var list: ListElement.State?

        /// 詳情頁「只看未收款」篩選，跨導覽保留
        var isShowingUnpaidOnly = false

        /// 呈現子 Feature 的狀態：表單元素與 sheet 的關閉進度
        var presentation = CampaignPresentationFeature.State()

        /// 已推入的詳情堆疊，同一時間最多一個
        var path = StackState<Path.State>()

        /// 目前詳情的開團識別值；沒有開啟詳情時為 `nil`
        var detailCampaignID: Campaign.ID? {
            guard let handle = path.last?.detail?.handle else {
                return nil
            }
            // 只由 reducer 與畫面讀取，兩者都在主執行緒執行但沒有標記 actor
            return MainActor.assumeIsolated {
                handle.host.viewState.campaignID
            }
        }

        /// 以指定詳情取代堆疊，成為唯一的詳情
        ///
        /// - Parameter handle: 詳情的共用 Store
        mutating func showDetail(_ handle: CampaignDetailStoreFactory.Handle) {
            path.removeAll()
            path.append(.detail(DetailElement.State(handle: handle)))
        }

        /// 清空所有詳情路徑，回到開團根清單
        mutating func clearDetail() {
            path.removeAll()
        }

        /// 移除指定的詳情；已經換成另一個詳情時不動
        ///
        /// - Parameter id: 要移除的詳情識別值
        mutating func closeDetail(id: ObjectIdentifier) {
            guard path.last?.detail?.id == id else {
                return
            }
            path.removeAll()
        }

        /// 移除所有共用 Store 元素；共用資料庫不能使用時不留著讀它的 Store
        mutating func removeStores() {
            list = nil
            path.removeAll()
            presentation = CampaignPresentationFeature.State()
        }
    }

    // MARK: - Action

    /// 容器的使用者操作、三種元素的事件、共用 Store 輸出轉成的事件與對根功能的委派
    enum Action {

        /// 使用者在容器畫面上的操作
        ///
        /// - Parameter action: 實際的操作
        case view(View)

        /// 跨 feature 意圖，由 ``RootFeature`` 轉發
        ///
        /// - Parameter action: 要交給根畫面的意圖
        case delegate(Delegate)

        /// 清單元素的事件
        ///
        /// - Parameter action: 元素送出的事件
        case list(ListElement.Action)

        /// 詳情導覽堆疊的事件
        ///
        /// - Parameter action: 堆疊元素的事件
        case path(StackActionOf<Path>)

        /// 呈現子 Feature 的事件
        ///
        /// - Parameter action: 表單的輸出、關閉與子層委派
        case presentation(CampaignPresentationFeature.Action)

        /// 前往一個目的地；清單、詳情與其他分頁都經過這裡
        ///
        /// - Parameter destination: 要前往的目的地
        case navigationRequested(AppDestination)

        /// 表單與詳情的提醒要求，交給開團清單的共用 Store
        ///
        /// - Parameter request: 提醒要求
        case reminderRequested(CampaignReminderRequest)

        /// 使用者切換只看未收款，之後建立的詳情沿用
        ///
        /// - Parameter isShowingUnpaidOnly: 是否只顯示尚未全部收款的客戶
        case unpaidOnlyChanged(Bool)

        /// 詳情要求關閉；帶著識別值，移除元素之後補送的要求不會關掉另一個詳情
        ///
        /// - Parameter id: 要關閉的詳情識別值
        case detailCloseRequested(ObjectIdentifier)

        /// 容器畫面送出的操作
        @CasePathable
        enum View: Equatable {

            /// 系統返回開團清單
            case detailClosed

            /// 下滑關閉表單時，表單的共用 Store 立刻交出的輸出
            ///
            /// - Parameter output: 要處理的輸出
            case formOutputReceived(CampaignEditFormViewOutput)

            /// 表單的 sheet 關閉動畫結束，輪到等待中的確認框或通知
            case formSheetDismissed
        }

        /// 開團功能可能發出的跨 feature 意圖
        @CasePathable
        enum Delegate: Equatable {

            /// 開團已刪除，由根功能同步訂單副本
            ///
            /// - Parameter name: 已刪除的開團名稱
            case campaignDeleted(name: String)

            /// 開團已改名，由根功能同步訂單副本
            ///
            /// - Parameters:
            ///   - from: 原開團名稱
            ///   - to: 儲存後的開團名稱
            case campaignRenamed(from: String, to: String)

            /// 前往開團分頁以外的畫面
            ///
            /// - Parameter destination: 要前往的目的地
            case navigationRequested(AppDestination)

            /// 訂單收款狀態變更，由根功能交給訂單寫入
            ///
            /// - Parameters:
            ///   - orderID: 收款狀態變更的訂單識別值
            ///   - status: 變更後的收款狀態
            case receiptStatusToggled(orderID: LedgerOrder.ID, status: PaymentReceiptStatus)
        }
    }

    // MARK: - Dependencies

    /// 推入詳情時建立它的共用 Store
    @Dependency(\.campaignDetailStoreFactory) private var campaignDetailStoreFactory

    /// 呈現表單時建立它的共用 Store
    @Dependency(\.campaignEditFormStoreFactory) private var campaignEditFormStoreFactory

    // MARK: - Body

    /// 組合呈現子 Feature 與兩種元素，路由邏輯在 `core(state:action:)`
    var body: some ReducerOf<Self> {
        Scope(state: \.presentation, action: \.presentation) {
            CampaignPresentationFeature()
        }

        Reduce(core)
            .ifLet(\.list, action: \.list) {
                ListElement()
            }
            .forEach(\.path, action: \.path)
    }
}

// MARK: - Nested Types

extension CampaignFeature {

    /// 開團清單的元素
    typealias ListElement = SharedStoreElementFeature<
        CampaignListViewState,
        any SharedPresentation.campaigns.CampaignListIntent,
        CampaignListViewOutput
    >

    /// 開團詳情的元素
    typealias DetailElement = SharedStoreElementFeature<
        CampaignDetailViewState,
        any SharedPresentation.campaigns.CampaignDetailIntent,
        CampaignDetailViewOutput
    >
}

// MARK: - Internal Method

extension CampaignFeature {

    /// 把清單的輸出轉成路由事件，收到 `.delegate` 與移除元素時補送都經過這裡
    ///
    /// - Parameter output: 清單共用 Store 的輸出
    /// - Returns: 路由事件
    static func action(forList output: CampaignListViewOutput) -> Action {
        switch output {
        case .navigate(let destination):
            .navigationRequested(destination)

        case .campaignDeleted(let name):
            .delegate(.campaignDeleted(name: name))
        }
    }

    /// 把詳情的輸出轉成路由事件，收到 `.delegate` 與移除元素時補送都經過這裡
    ///
    /// - Parameters:
    ///   - output: 詳情共用 Store 的輸出
    ///   - id: 送出輸出的詳情識別值
    /// - Returns: 路由事件
    static func action(
        forDetail output: CampaignDetailViewOutput,
        of id: ObjectIdentifier
    ) -> Action {
        switch output {
        case .navigate(let destination):
            .navigationRequested(destination)

        case .closeRequested:
            .detailCloseRequested(id)

        case .campaignDeleted(let name):
            .delegate(.campaignDeleted(name: name))

        case .reminderRequested(let request):
            .reminderRequested(request)

        case .unpaidOnlyChanged(let isShowingUnpaidOnly):
            .unpaidOnlyChanged(isShowingUnpaidOnly)

        case .receiptStatusToggleRequested(let orderID, let status):
            .delegate(.receiptStatusToggled(orderID: orderID, status: status))
        }
    }
}

extension CampaignFeature.State {

    /// 開團分頁持有的所有共用 Store，依畫面順序：清單、詳情、表單
    ///
    /// - Parameter embed: 把路由事件包成父層事件
    /// - Returns: 目前持有的共用 Store
    func sharedStores<ParentAction: SendableMetatype>(
        embed: @escaping @MainActor (_ action: CampaignFeature.Action) -> ParentAction
    ) -> [SharedStoreEntry<ParentAction>] {
        var entries: [SharedStoreEntry<ParentAction>] = []
        if let list {
            entries.append(
                SharedStoreEntry(list.handle) { output in
                    embed(CampaignFeature.action(forList: output))
                }
            )
        }
        entries += path.map { $0.sharedStore(embed: embed) }
        if let form = presentation.sharedStore(embed: { embed(.presentation($0)) }) {
            entries.append(form)
        }
        return entries
    }
}

extension CampaignFeature.Path.State {

    /// 這個元素持有的共用 Store
    ///
    /// 逐一列出每種畫面，新增畫面時編譯器要求在此決定
    ///
    /// - Parameter embed: 把路由事件包成父層事件
    /// - Returns: 元素持有的共用 Store
    func sharedStore<ParentAction: SendableMetatype>(
        embed: @escaping @MainActor (_ action: CampaignFeature.Action) -> ParentAction
    ) -> SharedStoreEntry<ParentAction> {
        switch self {
        case .detail(let element):
            let id = element.id
            return SharedStoreEntry(element.handle) { output in
                embed(CampaignFeature.action(forDetail: output, of: id))
            }
        }
    }
}

// MARK: - Private Method

private extension CampaignFeature {

    /// 處理畫面操作、三種元素的輸出與導覽，資料的讀寫都在共用 Store
    ///
    /// - Parameters:
    ///   - state: 路由狀態，直接就地修改
    ///   - action: 使用者操作、元素事件或輸出轉成的事件
    /// - Returns: 後續的事件或根功能同步意圖
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .view(.detailClosed):
            state.clearDetail()
            return .none

        case .view(.formOutputReceived(let output)):
            guard let id = state.presentation.form?.id else {
                return .none
            }
            return .send(
                .presentation(CampaignPresentationFeature.action(forForm: output, of: id))
            )

        case .view(.formSheetDismissed):
            state.presentation.finishFormClosing()
            return .none

        case .delegate:
            return .none

        case .list(.delegate(let output)):
            return .send(Self.action(forList: output))

        case .path(.element(id: let elementID, action: .detail(.delegate(let output)))):
            guard let id = state.path[id: elementID, case: \.detail]?.id else {
                return .none
            }
            return .send(Self.action(forDetail: output, of: id))

        case .path:
            return .none

        case .presentation(.delegate(.campaignRenamed(let from, let to))):
            return .send(.delegate(.campaignRenamed(from: from, to: to)))

        case .presentation(.delegate(.reminderRequested(let request))):
            return .send(.reminderRequested(request))

        case .presentation:
            return .none

        case .navigationRequested(let destination):
            return navigate(to: destination, state: &state)

        case .reminderRequested(let request):
            return deliver(request, to: state.list)

        case .unpaidOnlyChanged(let isShowingUnpaidOnly):
            state.isShowingUnpaidOnly = isShowingUnpaidOnly
            return .none

        case .detailCloseRequested(let id):
            state.closeDetail(id: id)
            return .none
        }
    }

    /// 開啟詳情或表單，其他目的地交給根功能
    ///
    /// 逐一列出每個種類，新增目的地時編譯器要求在此決定
    ///
    /// - Parameters:
    ///   - destination: 要前往的目的地
    ///   - state: 路由狀態，直接就地修改
    /// - Returns: 交給根功能的委派，沒有就回 `.none`
    func navigate(to destination: AppDestination, state: inout State) -> Effect<Action> {
        switch destination {
        case .campaignDetail(let campaignID):
            // 沒有清單時共用資料庫還不能使用，不建立讀它的 Store
            guard state.list != nil, state.detailCampaignID != campaignID else {
                return .none
            }
            let request = CampaignDetailStoreFactory.Request(
                campaignID: campaignID,
                isShowingUnpaidOnly: state.isShowingUnpaidOnly
            )
            state.showDetail(campaignDetailStoreFactory.make(request))
            return .none

        case .campaignForm(let campaignID):
            guard state.list != nil, state.presentation.form == nil else {
                return .none
            }
            state.presentation.presentForm(campaignEditFormStoreFactory.make(campaignID))
            return .none

        case .allCampaigns, .allOrders, .migrationStatus, .newOrder, .ordersOfCategory,
                .ordersOfCustomer:
            return .send(.delegate(.navigationRequested(destination)))
        }
    }

    /// 把提醒要求交給開團清單的共用 Store；直接送進 Store，清單的畫面不在時也會處理
    ///
    /// - Parameters:
    ///   - request: 提醒要求
    ///   - list: 清單的元素
    /// - Returns: 送出一次意圖的 Effect
    func deliver(
        _ request: CampaignReminderRequest,
        to list: ListElement.State?
    ) -> Effect<Action> {
        guard let handle = list?.handle else {
            // 表單與詳情只在清單存在時開啟，走到這裡代表關卡在寫入途中離開 `ready`
            AppLogger.sharedStore.error("開團清單不存在，提醒要求沒有處理")
            return .none
        }
        return .run { @MainActor _ in
            handle.host.send(
                SharedPresentation.campaigns.CampaignListIntent.ReminderRequested(
                    request: request.sharedReminderRequest
                )
            )
        }
    }
}
