//
//  PaymentMethodManagementFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture

/// 管理付款方式主檔，含新增、刪除、編輯名稱與分類旗標，以及編輯後對既有訂單的回溯確認
@Reducer
struct PaymentMethodManagementFeature {

    // MARK: - State

    /// 付款方式管理畫面狀態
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

        /// 表單關閉期間等待呈現的確認框
        var pendingAlert: Destination.State?

        /// 目前呈現中的表單或確認框
        @Presents var destination: Destination.State?

        /// 目前呈現中的寫入失敗通知，與 `destination` 分開呈現
        @Presents var notice: AlertState<Destination.Alert>?

        /// 付款方式更正流程的狀態
        var correction = PaymentMethodCorrectionFeature.State()

        /// 目前已排序的付款方式名稱
        var items: [String] {
            catalog.names(for: .paymentMethod)
        }

        /// 取得指定名稱的付款方式分類
        ///
        /// - Parameter name: 要查詢的付款方式名稱
        /// - Returns: 目錄中第一筆同名付款方式的旗標，找不到時沒有旗標
        func classification(for name: String) -> PaymentMethodFlags {
            catalog.paymentMethodFlags(named: name)
        }
    }

    // MARK: - Action

    /// 付款方式管理可處理的事件
    enum Action {

        /// 使用者可直接操作的事件
        ///
        /// - Parameter action: 付款方式管理畫面上的操作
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

        /// 付款方式更正子 Feature 的事件
        ///
        /// - Parameter action: 付款方式更正流程的事件
        case correction(PaymentMethodCorrectionFeature.Action)

        /// 刪除寫入結果
        ///
        /// - Parameter result: 寫入後的完整目錄或持久化錯誤
        case deleteResponse(Result<LookupCatalog, PersistenceError>)

        /// 主檔單次讀取結果
        ///
        /// - Parameter result: 讀出的目錄與讀取失敗的種類
        case itemsResponse(LookupCatalogReadResult)

        /// 付款方式管理畫面的使用者操作
        @CasePathable
        enum View {

            /// 畫面出現時觸發載入
            case task

            /// 使用者點擊新增按鈕
            case addButtonTapped

            /// 使用者要求刪除項目
            ///
            /// - Parameter name: 要刪除的付款方式名稱
            case deleteButtonTapped(name: String)

            /// 使用者要求編輯付款方式
            ///
            /// - Parameter name: 要編輯的付款方式名稱
            case editButtonTapped(name: String)

            /// 表單關閉動畫已完成
            case formSheetDismissed
        }

        /// 付款方式管理交給根畫面的結果
        @CasePathable
        enum Delegate: Equatable {

            /// 付款方式與訂單已一起更正
            ///
            /// - Parameter plan: 寫入完成的更正資料
            case paymentMethodEdited(PaymentMethodEditPlan)
        }
    }

    // MARK: - Dependencies

    /// 主檔讀寫入口
    @Dependency(\.lookupService) private var lookupService

    // MARK: - Body

    /// 組合付款方式更正、核心邏輯、確認框與寫入失敗通知的 reducer
    var body: some ReducerOf<Self> {
        Scope(state: \.correction, action: \.correction) {
            PaymentMethodCorrectionFeature()
        }
        Reduce(core)
            .ifLet(\.$destination, action: \.destination)
            .ifLet(\.$notice, action: \.notice)
        Reduce(releasePendingNotice)
    }
}

// MARK: - Private Method

private extension PaymentMethodManagementFeature {

    /// 處理付款方式管理畫面事件，更新狀態並啟動後續操作
    ///
    /// - Parameters:
    ///   - state: 目前的付款方式管理狀態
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
            state.destination = .add(LookupAddFormFeature.State(hasClassification: true))
            return .none

        case .view(.deleteButtonTapped(name: let name)):
            state.destination = .deleteConfirmation(name: name)
            return .none

        case .view(.editButtonTapped(name: let name)):
            state.destination = .editPaymentMethod(
                PaymentMethodEditFormFeature.State(
                    originalName: name,
                    flags: state.catalog.paymentMethodFlags(named: name)
                )
            )
            return .none

        case .view(.formSheetDismissed):
            return presentPendingAfterFormSheetDismissal(state: &state)

        case .delegate:
            return .none

        case .destination(.dismiss):
            if state.destination?.add != nil || state.destination?.editPaymentMethod != nil {
                state.queue.beginFormSheetDismissing()
            }
            return .none

        case .destination(.presented(.add(.delegate(.saved(let name, let flags))))):
            state.destination = nil
            state.queue.beginFormSheetDismissing()
            let operations = LookupItemOperations(lookupService: lookupService)
            let addition = LookupItemAddition(name: name, flags: flags)
            return .run { send in
                let result = await operations.add(addition, kind: .paymentMethod)
                await send(.addResponse(result))
            }

        case .destination(.presented(.alert(.confirmDelete(name: let name)))):
            let operations = LookupItemOperations(lookupService: lookupService)
            return .run { send in
                let result = await operations.delete(name: name, kind: .paymentMethod)
                await send(.deleteResponse(result))
            }

        case .destination(.presented(.alert(.confirmPaymentMethodEdit))):
            return .send(.correction(.confirmed))

        case .destination(.presented(.alert(.cancelPaymentMethodEdit))):
            return .send(.correction(.cancelled))

        case .destination(
            .presented(
                .editPaymentMethod(.delegate(.saved(let originalName, let newName, let flags)))
            )
        ):
            state.destination = nil
            state.queue.beginFormSheetDismissing()
            return .send(
                .correction(.requested(originalName: originalName, newName: newName, flags: flags))
            )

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

        case .correction(.delegate(.confirmationRequired(let count))):
            let confirmation = Destination.State.retroactiveConfirmation(affectedOrderCount: count)
            if state.queue.isFormSheetDismissing {
                state.pendingAlert = confirmation
            } else {
                state.destination = confirmation
            }
            return .none

        case .correction(.delegate(.edited(let plan))):
            return .send(.delegate(.paymentMethodEdited(plan)))

        case .correction(.delegate(.failed)):
            presentNotice(.paymentMethodEdit, state: &state)
            return .none

        case .correction:
            return .none

        case .deleteResponse(.success(let catalog)):
            state.$catalog.withLock { $0 = catalog }
            return .none

        case .deleteResponse(.failure):
            presentNotice(.delete, state: &state)
            return .none

        case .itemsResponse(let result):
            if result.failedKinds.contains(.paymentMethod) {
                state.hasLoadFailed = true
            } else {
                state.$catalog.withLock {
                    $0.replaceItems(of: .paymentMethod, from: result.catalog)
                }
                state.hasLoaded = true
                state.hasLoadFailed = false
            }
            return .none
        }
    }

    /// 表單 sheet 關閉動畫結束後，沒有新目的地時呈現暫存的回溯確認，再放出暫存的寫入失敗通知
    ///
    /// - Parameter state: 目前的付款方式管理狀態
    /// - Returns: 沒有後續操作，固定回 `.none`
    func presentPendingAfterFormSheetDismissal(state: inout State) -> Effect<Action> {
        if state.destination == nil, let pendingAlert = state.pendingAlert {
            state.destination = pendingAlert
            state.pendingAlert = nil
        }
        if let notice = state.queue.finishFormSheetDismissing(
            hasDestination: state.destination != nil,
            hasPresentedNotice: state.notice != nil
        ) {
            state.notice = LookupAlerts.notice(notice)
        }
        return .none
    }

    /// 將可呈現的失敗通知寫入狀態，佇列負責暫存或丟棄
    ///
    /// - Parameters:
    ///   - notice: 寫入失敗的通知種類
    ///   - state: 要更新的付款方式管理狀態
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
    ///   - state: 要更新的付款方式管理狀態
    ///   - action: 這次收到的事件，此處只檢查目的地處理後的狀態
    /// - Returns: 沒有後續操作，固定回 `.none`
    func releasePendingNotice(state: inout State, action: Action) -> Effect<Action> {
        if let failure = state.queue.releasePendingNotice(
            hasDestination: state.destination != nil,
            hasPresentedNotice: state.notice != nil
        ) {
            state.notice = LookupAlerts.notice(failure)
        }
        return .none
    }
}
