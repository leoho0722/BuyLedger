//
//  LookupManagementFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

import ComposableArchitecture

/// 管理商品類別與對帳狀態的主檔項目，訂單來源與付款方式各由自己的管理 Feature 管理
@Reducer
struct LookupManagementFeature {

    // MARK: - State

    /// 主檔管理畫面狀態
    @ObservableState
    struct State: Equatable, Identifiable {

        /// 此狀態管理的主檔種類
        let kind: LookupManagedKind

        /// 五種主檔共用的目錄
        @Shared(.lookupCatalog) var catalog: LookupCatalog

        /// 是否已發生首次載入失敗
        var hasLoadFailed = false

        /// 是否已完成首次載入
        var hasLoaded = false

        /// 表單關閉與一次性失敗通知的呈現次序
        var queue = LookupPresentationQueue()

        /// 目前呈現中的表單或確認框
        @Presents var destination: Destination.State?

        /// 目前呈現中的寫入失敗通知，與 `destination` 分開呈現
        @Presents var notice: AlertState<Destination.Alert>?

        /// 以主檔種類作為根畫面的識別值
        var id: LookupManagedKind {
            kind
        }

        /// 目前已排序的主檔項目
        var items: [String] {
            catalog.names(for: kind.lookupKind)
        }
    }

    // MARK: - Action

    /// 主檔管理可處理的事件
    enum Action {

        /// 使用者可直接操作的事件
        ///
        /// - Parameter action: 主檔管理畫面上的操作
        case view(View)

        /// 交給根畫面處理的結果
        ///
        /// - Parameter action: 要轉送給根畫面的結果
        case delegate(Delegate)

        /// 表單與確認框的目的地事件
        ///
        /// - Parameter action: 目前目的地的呈現事件
        case destination(PresentationAction<Destination.Action>)

        /// 寫入失敗通知的呈現事件
        ///
        /// - Parameter action: 通知 alert 的呈現事件
        case notice(PresentationAction<Destination.Alert>)

        /// 新增寫入結果
        ///
        /// - Parameter result: 寫入後的完整目錄或持久化錯誤
        case addResponse(Result<LookupCatalog, PersistenceError>)

        /// 刪除寫入結果
        ///
        /// - Parameter result: 寫入後的完整目錄或持久化錯誤
        case deleteResponse(Result<LookupCatalog, PersistenceError>)

        /// 主檔單次讀取結果
        ///
        /// - Parameter result: 讀出的目錄與讀取失敗的種類
        case itemsResponse(LookupCatalogReadResult)

        /// 改名寫入結果
        ///
        /// - Parameter result: 已寫入的新舊名稱與完整目錄，或持久化錯誤
        case renameResponse(Result<LookupRenameOutcome, PersistenceError>)

        /// 主檔管理畫面的使用者操作
        @CasePathable
        enum View {

            /// 畫面出現時觸發載入
            case task

            /// 使用者點擊新增按鈕
            case addButtonTapped

            /// 使用者要求刪除項目
            ///
            /// - Parameter name: 要刪除的主檔名稱
            case deleteButtonTapped(name: String)

            /// 表單關閉動畫已完成
            case formSheetDismissed

            /// 使用者要求重新命名項目
            ///
            /// - Parameter name: 要重新命名的主檔名稱
            case renameButtonTapped(name: String)
        }

        /// 主檔管理交給根畫面的結果
        @CasePathable
        enum Delegate: Equatable {

            /// 主檔項目已成功改名
            ///
            /// - Parameter rename: 已寫入的新舊名稱
            case itemRenamed(LookupItemRename)
        }
    }

    // MARK: - Dependencies

    /// 主檔讀寫與改名清理操作入口
    @Dependency(\.lookupService) private var lookupService

    // MARK: - Body

    /// 組合核心邏輯、確認框與寫入失敗通知的 reducer
    var body: some ReducerOf<Self> {
        Reduce(core)
            .ifLet(\.$destination, action: \.destination)
            .ifLet(\.$notice, action: \.notice)
        Reduce(releasePendingNotice)
    }
}

// MARK: - Private Method

private extension LookupManagementFeature {

    /// 處理主檔畫面事件，更新狀態並啟動後續操作
    ///
    /// - Parameters:
    ///   - state: 目前的主檔管理狀態
    ///   - action: 這次收到的主檔事件
    /// - Returns: 接下來要執行的操作，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .view(.task):
            guard !state.hasLoaded else {
                return .none
            }
            let operations = LookupItemOperations(lookupService: lookupService)
            return .run { send in
                let result = await operations.load()
                await send(.itemsResponse(result))
            }

        case .view(.addButtonTapped):
            state.destination = .add(LookupAddFormFeature.State(hasClassification: false))
            return .none

        case .view(.deleteButtonTapped(name: let name)):
            state.destination = .deleteConfirmation(name: name)
            return .none

        case .view(.formSheetDismissed):
            if let notice = state.queue.finishFormSheetDismissing(
                hasDestination: state.destination != nil,
                hasPresentedNotice: state.notice != nil
            ) {
                state.notice = LookupAlerts.notice(notice)
            }
            return .none

        case .view(.renameButtonTapped(name: let name)):
            state.destination = .rename(LookupRenameFormFeature.State(originalName: name))
            return .none

        case .delegate:
            return .none

        case .destination(.dismiss):
            if state.destination?.add != nil || state.destination?.rename != nil {
                state.queue.beginFormSheetDismissing()
            }
            return .none

        case .destination(.presented(.add(.delegate(.saved(let name, let flags))))):
            state.destination = nil
            state.queue.beginFormSheetDismissing()
            let operations = LookupItemOperations(lookupService: lookupService)
            let addition = LookupItemAddition(name: name, flags: flags)
            let kind = state.kind.lookupKind
            return .run { send in
                let result = await operations.add(addition, kind: kind)
                await send(.addResponse(result))
            }

        case .destination(.presented(.alert(.confirmDelete(name: let name)))):
            let operations = LookupItemOperations(lookupService: lookupService)
            let kind = state.kind.lookupKind
            return .run { send in
                let result = await operations.delete(name: name, kind: kind)
                await send(.deleteResponse(result))
            }

        case .destination(.presented(.rename(.delegate(.saved(let oldName, let newName))))):
            state.destination = nil
            state.queue.beginFormSheetDismissing()
            let operations = LookupItemOperations(lookupService: lookupService)
            let rename = LookupItemRename(oldName: oldName, newName: newName)
            let kind = state.kind
            return .run { send in
                let result = await operations.rename(rename, kind: kind)
                await send(.renameResponse(result))
            }

        case .destination:
            return .none

        case .notice:
            return .none

        case .addResponse(.success(let catalog)):
            state.$catalog.withLock { $0 = catalog }
            return .none

        case .addResponse(.failure):
            presentNotice(.add, state: &state)
            return .none

        case .deleteResponse(.success(let catalog)):
            state.$catalog.withLock { $0 = catalog }
            return .none

        case .deleteResponse(.failure):
            presentNotice(.delete, state: &state)
            return .none

        case .itemsResponse(let result):
            let kind = state.kind.catalogKind
            if result.failedKinds.contains(kind) {
                state.hasLoadFailed = true
            } else {
                state.$catalog.withLock { $0.replaceItems(of: kind, from: result.catalog) }
                state.hasLoaded = true
                state.hasLoadFailed = false
            }
            return .none

        case .renameResponse(.success(let outcome)):
            if let catalog = outcome.catalog {
                state.$catalog.withLock { $0 = catalog }
            }
            return .send(.delegate(.itemRenamed(outcome.rename)))

        case .renameResponse(.failure):
            presentNotice(.rename, state: &state)
            return .none
        }
    }

    /// 將可呈現的失敗通知寫入狀態，佇列負責暫存或丟棄
    ///
    /// - Parameters:
    ///   - notice: 寫入失敗的通知種類
    ///   - state: 要更新的主檔管理狀態
    func presentNotice(_ notice: LookupNotice, state: inout State) {
        if let notice = state.queue.present(
            notice,
            hasDestination: state.destination != nil,
            hasPresentedNotice: state.notice != nil
        ) {
            state.notice = LookupAlerts.notice(notice)
        }
    }

    /// 目的地已清空且表單不在關閉中時，把暫存的寫入失敗通知放進通知狀態
    ///
    /// - Parameters:
    ///   - state: 要更新的主檔管理狀態
    ///   - action: 這次收到的主檔事件，此處只檢查目的地處理後的狀態
    /// - Returns: 沒有後續操作，固定回 `.none`
    func releasePendingNotice(state: inout State, action: Action) -> Effect<Action> {
        if let notice = state.queue.releasePendingNotice(
            hasDestination: state.destination != nil,
            hasPresentedNotice: state.notice != nil
        ) {
            state.notice = LookupAlerts.notice(notice)
        }
        return .none
    }
}
