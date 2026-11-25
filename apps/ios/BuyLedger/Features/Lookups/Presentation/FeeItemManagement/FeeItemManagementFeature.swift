//
//  FeeItemManagementFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import Foundation

/// 管理費用項目主檔，含新增、編輯與刪除，改名或合併後通知上層同步引用的訂單
@Reducer
struct FeeItemManagementFeature {

    // MARK: - State

    /// 費用項目管理畫面狀態
    @ObservableState
    struct State: Equatable {

        /// 五種主檔共用的目錄
        @Shared(.lookupCatalog) var catalog: LookupCatalog

        /// 是否已發生首次載入失敗
        var hasLoadFailed = false

        /// 是否已完成首次載入
        var hasLoaded = false

        /// 表單關閉與一次性通知的呈現次序
        var queue = LookupPresentationQueue()

        /// 目前呈現中的表單或確認框
        @Presents var destination: Destination.State?

        /// 目前呈現中的寫入通知，與 `destination` 分開呈現
        @Presents var notice: AlertState<Destination.Alert>?

        /// 依名稱排序的費用項目
        var items: [FeeItemInfo] {
            catalog.feeItems.sorted { lhs, rhs in
                LookupNameOrdering.areInIncreasingOrder(lhs.name, rhs.name)
            }
        }

        /// 依名稱排序的費用項目名稱，畫面的清單以名稱定位列
        var itemNames: [String] {
            items.map(\.name)
        }

        /// 依名稱找出費用項目並組出列的副標題，找不到時為 `nil`
        ///
        /// - Parameters:
        ///   - name: 費用項目名稱
        ///   - locale: 畫面語系，比例以它格式化為百分比
        /// - Returns: 副標題，比例顯示百分比，固定金額顯示 TWD 金額
        func rowSubtitle(forName name: String, locale: Locale) -> LocalizedStringResource? {
            guard let item = catalog.feeItems.first(where: { $0.name == name }) else {
                return nil
            }
            switch item.calculation {
            case .rate:
                let percent = item.defaultValue.formatted(
                    .percent.precision(.fractionLength(0...2)).locale(locale)
                )
                return LocalizedStringResource(
                    "orders.lookup.label.feeItemRateSubtitle",
                    defaultValue: "\(percent)"
                )

            case .fixedAmount:
                let amount = item.defaultValue.formatted(.twd(locale: locale))
                return LocalizedStringResource(
                    "orders.lookup.label.feeItemFixedSubtitle",
                    defaultValue: "\(amount)"
                )
            }
        }
    }

    // MARK: - Action

    /// 費用項目管理可處理的事件
    enum Action {

        /// 使用者可直接操作的事件
        ///
        /// - Parameter action: 費用項目管理畫面上的操作
        case view(View)

        /// 交給根畫面處理的結果
        ///
        /// - Parameter action: 要轉送給根畫面的結果
        case delegate(Delegate)

        /// 表單與確認框的目的地事件
        ///
        /// - Parameter action: 目前目的地的呈現事件
        case destination(PresentationAction<Destination.Action>)

        /// 寫入通知的呈現事件
        ///
        /// - Parameter action: 通知 alert 的呈現事件
        case notice(PresentationAction<Destination.Alert>)

        /// 新增寫入結果
        ///
        /// - Parameter result: 寫入結果、被業務規則拒絕的原因或持久化錯誤
        case addResponse(Result<FeeItemWriteOutcome, PersistenceError>)

        /// 刪除寫入結果
        ///
        /// - Parameter result: 寫入後的完整目錄或持久化錯誤
        case deleteResponse(Result<LookupCatalog, PersistenceError>)

        /// 主檔單次讀取結果
        ///
        /// - Parameter result: 讀出的目錄與讀取失敗的種類
        case itemsResponse(LookupCatalogReadResult)

        /// 修改寫入結果
        ///
        /// - Parameters:
        ///   - result: 寫入結果、被業務規則拒絕的原因或持久化錯誤
        ///   - isRename: 名稱是否改變，決定失敗時的通知文案
        case updateResponse(result: Result<FeeItemWriteOutcome, PersistenceError>, isRename: Bool)

        /// 費用項目管理畫面的使用者操作
        @CasePathable
        enum View {

            /// 畫面出現時觸發載入
            case task

            /// 使用者點擊新增按鈕
            case addButtonTapped

            /// 使用者要求刪除項目
            ///
            /// - Parameter name: 要刪除的費用項目名稱
            case deleteButtonTapped(name: String)

            /// 使用者要求編輯項目
            ///
            /// - Parameter name: 要編輯的費用項目名稱
            case editButtonTapped(name: String)

            /// 表單關閉動畫已完成
            case formSheetDismissed
        }

        /// 費用項目管理交給根畫面的結果
        @CasePathable
        enum Delegate: Equatable {

            /// 費用項目改名或合併已寫入完成，交易同時回傳費用清單被改寫的訂單
            ///
            /// - Parameter orders: 交易回傳的已改寫訂單，不含照片
            case feeItemOrdersRewritten([LedgerOrder])
        }
    }

    // MARK: - Dependencies

    /// 主檔讀寫入口
    @Dependency(\.lookupService) private var lookupService

    // MARK: - Body

    /// 組合核心邏輯、表單與確認框、寫入通知的 reducer
    var body: some ReducerOf<Self> {
        Reduce(core)
            .ifLet(\.$destination, action: \.destination)
            .ifLet(\.$notice, action: \.notice)
        Reduce(releasePendingNotice)
    }
}

// MARK: - Private Method

private extension FeeItemManagementFeature {

    /// 處理費用項目管理畫面事件，更新狀態並啟動後續操作
    ///
    /// - Parameters:
    ///   - state: 目前的費用項目管理狀態
    ///   - action: 這次收到的事件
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
            state.destination = .add(
                FeeItemEditFormFeature.State(original: nil, catalog: state.catalog)
            )
            return .none

        case .view(.deleteButtonTapped(name: let name)):
            state.destination = .deleteConfirmation(name: name)
            return .none

        case .view(.editButtonTapped(name: let name)):
            guard let original = state.catalog.feeItems.first(where: { $0.name == name }) else {
                return .none
            }
            state.destination = .edit(
                FeeItemEditFormFeature.State(original: original, catalog: state.catalog)
            )
            return .none

        case .view(.formSheetDismissed):
            if let notice = state.queue.finishFormSheetDismissing(
                hasDestination: state.destination != nil,
                hasPresentedNotice: state.notice != nil
            ) {
                state.notice = LookupAlerts.notice(notice)
            }
            return .none

        case .delegate:
            return .none

        case .destination(.dismiss):
            if state.destination?.add != nil || state.destination?.edit != nil {
                state.queue.beginFormSheetDismissing()
            }
            return .none

        case .destination(.presented(.add(.delegate(.saved(let submission))))):
            state.destination = nil
            state.queue.beginFormSheetDismissing()
            let operations = itemOperations()
            let feeItem = submission.item
            return .run { send in
                let result = await operations.add(feeItem)
                await send(.addResponse(result))
            }

        case .destination(.presented(.alert(.confirmDelete(name: let name)))):
            let operations = itemOperations()
            return .run { send in
                let result = await operations.delete(name: name)
                await send(.deleteResponse(result))
            }

        case .destination(.presented(.edit(.delegate(.saved(let submission))))):
            return saveEditedItem(submission, state: &state)

        case .destination:
            return .none

        case .notice:
            return .none

        case .addResponse(.success(.written(let result))):
            state.$catalog.withLock { $0 = result.catalog }
            return .none

        case .addResponse(.success(.rejected(let rejection))):
            presentNotice(.feeItemRejected(rejection), state: &state)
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
            if result.failedKinds.contains(.feeItem) {
                state.hasLoadFailed = true
            } else {
                state.$catalog.withLock {
                    $0.replaceItems(of: .feeItem, from: result.catalog)
                }
                state.hasLoaded = true
                state.hasLoadFailed = false
            }
            return .none

        case .updateResponse(result: .success(.written(let result)), isRename: let isRename):
            state.$catalog.withLock { $0 = result.catalog }
            guard isRename else {
                return .none
            }
            return .send(.delegate(.feeItemOrdersRewritten(result.affectedOrders)))

        case .updateResponse(result: .success(.rejected(let rejection)), isRename: _):
            presentNotice(.feeItemRejected(rejection), state: &state)
            return .none

        case .updateResponse(result: .failure, isRename: let isRename):
            presentNotice(isRename ? .rename : .feeItemUpdate, state: &state)
            return .none
        }
    }

    /// 用本畫面取得的 Service 組出費用項目的主檔操作物件
    ///
    /// - Returns: 可新增、刪除與修改費用項目的操作物件
    func itemOperations() -> FeeItemOperations {
        FeeItemOperations(lookupService: lookupService)
    }

    /// 關閉編輯表單並寫入修改後的費用項目，名稱改變時由上層同步引用的訂單
    ///
    /// - Parameters:
    ///   - submission: 表單送出的費用項目與撞名處理方式
    ///   - state: 目前的費用項目管理狀態
    /// - Returns: 寫入修改的效果，沒有原名稱時為 `.none`
    func saveEditedItem(_ submission: FeeItemEditSubmission, state: inout State) -> Effect<Action> {
        guard let originalName = submission.originalName else {
            return .none
        }
        state.destination = nil
        state.queue.beginFormSheetDismissing()
        let operations = itemOperations()
        let edited = submission.item
        let collision = submission.collision
        let isRename = originalName != edited.name
        return .run { send in
            let result = await operations.update(
                originalName: originalName,
                edited: edited,
                onCollision: collision
            )
            await send(.updateResponse(result: result, isRename: isRename))
        }
    }

    /// 將可呈現的失敗通知寫入狀態，佇列負責暫存或丟棄
    ///
    /// - Parameters:
    ///   - notice: 寫入失敗的通知種類
    ///   - state: 要更新的費用項目管理狀態
    func presentNotice(_ notice: LookupNotice, state: inout State) {
        if let notice = state.queue.present(
            notice,
            hasDestination: state.destination != nil,
            hasPresentedNotice: state.notice != nil
        ) {
            state.notice = LookupAlerts.notice(notice)
        }
    }

    /// 目的地已清空且表單不在關閉中時，把暫存的寫入通知放進通知狀態
    ///
    /// - Parameters:
    ///   - state: 要更新的費用項目管理狀態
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
