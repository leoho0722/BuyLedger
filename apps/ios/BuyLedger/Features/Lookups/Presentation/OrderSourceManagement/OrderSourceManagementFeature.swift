//
//  OrderSourceManagementFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture

/// 管理訂單來源主檔，含新增、改名與刪除，改名成功後通知上層同步引用的訂單
@Reducer
struct OrderSourceManagementFeature {

    // MARK: - State

    /// 訂單來源管理畫面狀態
    @ObservableState
    struct State: Equatable {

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

        /// 目前已排序的訂單來源名稱
        var items: [String] {
            catalog.names(for: .orderSource)
        }
    }

    // MARK: - Action

    /// 訂單來源管理可處理的事件
    enum Action {

        /// 使用者可直接操作的事件
        ///
        /// - Parameter action: 訂單來源管理畫面上的操作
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

        /// 整份設定寫入結果
        ///
        /// - Parameters:
        ///   - result: 寫入結果、被業務規則拒絕的原因或持久化錯誤
        ///   - rename: 名稱改變時的新舊名稱，沒有改名時為 `nil`
        case updateResponse(result: Result<OrderSourceWriteOutcome, PersistenceError>, rename: LookupItemRename?)

        /// 訂單來源管理畫面的使用者操作
        @CasePathable
        enum View {

            /// 畫面出現時觸發載入
            case task

            /// 使用者點擊新增按鈕
            case addButtonTapped

            /// 使用者要求刪除項目
            ///
            /// - Parameter name: 要刪除的訂單來源名稱
            case deleteButtonTapped(name: String)

            /// 表單關閉動畫已完成
            case formSheetDismissed

            /// 使用者要求編輯訂單來源，開啟包含名稱、費用與接受的付款方式的表單
            ///
            /// - Parameter name: 要編輯的訂單來源名稱
            case editButtonTapped(name: String)
        }

        /// 訂單來源管理交給根畫面的結果
        @CasePathable
        enum Delegate: Equatable {

            /// 訂單來源已成功改名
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

private extension OrderSourceManagementFeature {

    /// 處理訂單來源管理畫面事件，更新狀態並啟動後續操作
    ///
    /// - Parameters:
    ///   - state: 目前的訂單來源管理狀態
    ///   - action: 這次收到的事件
    /// - Returns: 接下來要執行的操作，沒有就回 `.none`
    func core(state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .view(.task):
            guard !state.hasLoaded else {
                return .none
            }
            let operations = itemOperations()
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

        case .view(.editButtonTapped(name: let name)):
            let original = state.catalog.orderSourceInfos.first { $0.name == name }
            guard let original else {
                return .none
            }
            state.destination = .edit(
                OrderSourceEditFormFeature.State(original: original, catalog: state.catalog)
            )
            return .none

        case .delegate:
            return .none

        case .destination(.dismiss):
            if state.destination?.add != nil || state.destination?.edit != nil {
                state.queue.beginFormSheetDismissing()
            }
            return .none

        case .destination(.presented(.add(.delegate(.saved(let name, let flags))))):
            state.destination = nil
            state.queue.beginFormSheetDismissing()
            let operations = itemOperations()
            let addition = LookupItemAddition(name: name, flags: flags)
            return .run { send in
                let result = await operations.add(addition, kind: .orderSource)
                await send(.addResponse(result))
            }

        case .destination(.presented(.alert(.confirmDelete(name: let name)))):
            let operations = itemOperations()
            return .run { send in
                let result = await operations.delete(name: name, kind: .orderSource)
                await send(.deleteResponse(result))
            }

        case .destination(.presented(.edit(.delegate(.saved(let submission))))):
            return saveEditedSource(submission, state: &state)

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
            if result.failedKinds.contains(.orderSource) {
                state.hasLoadFailed = true
            } else {
                state.$catalog.withLock {
                    $0.replaceItems(of: .orderSource, from: result.catalog)
                }
                state.hasLoaded = true
                state.hasLoadFailed = false
            }
            return .none

        case .updateResponse(result: .success(.written(let catalog)), rename: let rename):
            state.$catalog.withLock { $0 = catalog }
            guard let rename else {
                return .none
            }
            return .send(.delegate(.itemRenamed(rename)))

        case .updateResponse(result: .success(.rejected(let rejection)), rename: _):
            presentNotice(.orderSourceRejected(rejection), state: &state)
            return .none

        case .updateResponse(result: .failure, rename: _):
            presentNotice(.orderSourceUpdate, state: &state)
            return .none
        }
    }

    /// 用本畫面取得的 Service 組出主檔操作物件
    ///
    /// - Returns: 可載入、變更與改名主檔的操作物件
    func itemOperations() -> LookupItemOperations {
        LookupItemOperations(lookupService: lookupService)
    }

    /// 關閉編輯表單並寫入訂單來源的整份設定，名稱改變時通知上層同步引用的訂單
    ///
    /// - Parameters:
    ///   - submission: 表單送出的訂單來源與撞名處理方式
    ///   - state: 目前的訂單來源管理狀態
    /// - Returns: 寫入整份設定的效果
    func saveEditedSource(
        _ submission: OrderSourceEditSubmission,
        state: inout State
    ) -> Effect<Action> {
        state.destination = nil
        state.queue.beginFormSheetDismissing()
        let operations = itemOperations()
        let change = LookupItemRename(
            oldName: submission.originalName,
            newName: submission.edited.name
        )
        let rename: LookupItemRename? = change.normalizedNewName == nil ? nil : change
        return .run { send in
            let result = await operations.updateOrderSource(
                originalName: submission.originalName,
                edited: submission.edited,
                onCollision: submission.collision
            )
            await send(.updateResponse(result: result, rename: rename))
        }
    }

    /// 將可呈現的失敗通知寫入狀態，佇列負責暫存或丟棄
    ///
    /// - Parameters:
    ///   - notice: 寫入失敗的通知種類
    ///   - state: 要更新的訂單來源管理狀態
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
    ///   - state: 要更新的訂單來源管理狀態
    ///   - action: 這次收到的事件，此處只檢查目的地處理後的狀態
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
