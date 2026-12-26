//
//  OrderWritesFeature.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import Foundation

/// 執行訂單寫入與交易後的調整，更新共用訂單，失敗交由容器呈現
@Reducer
struct OrderWritesFeature {

    // MARK: - State

    /// 與容器共用的訂單寫入狀態
    @ObservableState
    struct State: Equatable {

        /// 在成功回應或交易後的調整請求更新的訂單來源
        @Shared var orders: [LedgerOrder]

        /// 每筆訂單還沒有回應的寫入數量；沒有回應之前，畫面上的內容可能已經過期
        var pendingWriteCounts: [LedgerOrder.ID: Int] = [:]

        /// 已經先套用到畫面、還沒有回應的合併數量；大於零時畫面的內容比資料庫新
        var pendingMergeCount = 0

        /// 接收容器持有的訂單引用
        ///
        /// - Parameter orders: 共用訂單清單
        init(orders: Shared<[LedgerOrder]>) {
            self._orders = orders
        }

        /// 檢查訂單是否還有沒有回應的寫入
        ///
        /// - Parameter id: 訂單編號
        /// - Returns: 有寫入還沒有回應時為 `true`
        func hasPendingWrite(of id: LedgerOrder.ID) -> Bool {
            pendingWriteCounts[id] != nil
        }

        /// 是否有任何訂單的寫入還沒有回應
        var hasPendingWrites: Bool {
            !pendingWriteCounts.isEmpty
        }

        /// 記錄一次送出的寫入
        ///
        /// - Parameter ids: 這次寫入的訂單編號
        mutating func beginWrite(of ids: [LedgerOrder.ID]) {
            for id in ids {
                pendingWriteCounts[id, default: 0] += 1
            }
        }

        /// 清除一次已經回應的寫入，成功與失敗都要清除
        ///
        /// - Parameter ids: 這次寫入的訂單編號
        mutating func finishWrite(of ids: [LedgerOrder.ID]) {
            for id in ids {
                let count = pendingWriteCounts[id, default: 0] - 1
                pendingWriteCounts[id] = count > 0 ? count : nil
            }
        }

        /// 把訂單換成目前保存的內容，並移除已不存在的訂單；等待期間被刪除的訂單不會重新插入
        ///
        /// - Parameters:
        ///   - ids: 這次寫入的訂單編號
        ///   - storedOrders: 目前保存的訂單，不在裡面的編號代表已經刪除
        /// - Returns: 從清單移除的訂單編號
        mutating func replaceOrders(
            _ ids: [LedgerOrder.ID],
            with storedOrders: [LedgerOrder]
        ) -> [LedgerOrder.ID] {
            let storedByID = Dictionary(storedOrders.map { ($0.id, $0) }) { _, latest in latest }
            let removedIDs = Set(ids).subtracting(storedByID.keys)
            let presentedRemovedIDs = orders.map(\.id).filter(removedIDs.contains)
            $orders.withLock {
                $0 = $0.compactMap { order in
                    removedIDs.contains(order.id) ? nil : storedByID[order.id] ?? order
                }
            }
            return presentedRemovedIDs
        }
    }

    // MARK: - Action

    /// 父層請求、各操作的單一回應與交回容器的結果
    enum Action {

        /// 交回容器的呈現與選取意圖
        ///
        /// - Parameter action: 寫入結果
        case delegate(Delegate)

        /// 改變多筆訂單的狀態，拒絕直接設為已合併
        ///
        /// - Parameters:
        ///   - orders: 要更新的訂單與畫面上的狀態
        ///   - status: 目標狀態
        case batchStatusChangeRequested(orders: [SeenOrder], status: OrderStatus)

        /// 批次狀態寫入的唯一結果
        ///
        /// - Parameters:
        ///   - ids: 這次寫入的訂單編號
        ///   - result: 更新後的訂單或失敗原因
        case batchStatusResponse(
            ids: [LedgerOrder.ID],
            result: Result<[LedgerOrder], OrderError>
        )

        /// 套用開團或主檔交易完成後的訂單調整
        ///
        /// - Parameter request: 開團刪除、開團改名或主檔改名
        case cascadeRequested(OrdersCascadeRequest)

        /// 刪除指定訂單
        ///
        /// - Parameter id: 訂單編號
        case deleteRequested(LedgerOrder.ID)

        /// 刪除寫入的唯一結果
        ///
        /// - Parameters:
        ///   - id: 要刪除的訂單編號
        ///   - result: 刪除成功或持久化失敗
        case deleteResponse(id: LedgerOrder.ID, result: Result<Void, PersistenceError>)

        /// 合併持久化的唯一結果，失敗時於 reducer 內回復來源訂單
        ///
        /// - Parameters:
        ///   - plan: 合併結果與來源訂單
        ///   - result: 合併交易成功或失敗
        case mergeResponse(plan: OrderMergeSavePlan, result: Result<Void, OrderError>)

        /// 收款狀態寫入的唯一結果
        ///
        /// - Parameters:
        ///   - id: 訂單編號
        ///   - result: 更新後的訂單或失敗原因
        case receiptResponse(id: LedgerOrder.ID, result: Result<[LedgerOrder], OrderError>)

        /// 切換單筆收款狀態
        ///
        /// - Parameters:
        ///   - id: 訂單編號
        ///   - status: 目標收款狀態
        case receiptToggleRequested(id: LedgerOrder.ID, status: PaymentReceiptStatus)

        /// 依草稿解析出的建立、更新與照片意圖儲存
        ///
        /// - Parameter edit: 待寫入的表單快照，包含合併流程的來源訂單與照片
        case saveRequested(OrderEditFeature.State)

        /// 草稿寫入的唯一結果
        ///
        /// - Parameters:
        ///   - draft: 寫入意圖與訂單
        ///   - result: 寫入成功或失敗原因
        case saveResponse(draft: OrderDraft.WriteResult, result: Result<Void, OrderError>)

        /// 改變單筆狀態，拒絕直接設為已合併
        ///
        /// - Parameters:
        ///   - id: 訂單編號
        ///   - status: 目標狀態
        case statusChangeRequested(id: LedgerOrder.ID, status: OrderStatus)

        /// 單筆狀態寫入的唯一結果
        ///
        /// - Parameters:
        ///   - id: 訂單編號
        ///   - result: 更新後的訂單或失敗原因
        case statusResponse(id: LedgerOrder.ID, result: Result<[LedgerOrder], OrderError>)

        /// 以主檔交易回傳的已改寫訂單原樣替換現存訂單，不重算、不落盤
        ///
        /// - Parameter orders: 主檔交易完成後的權威訂單快照
        case storedOrdersApplyRequested([LedgerOrder])

        /// 容器負責的寫入後續操作
        @CasePathable
        enum Delegate: Equatable {

            /// 請容器沿既有寫入失敗流程呈現
            ///
            /// - Parameter failure: 操作失敗或拒絕原因
            case failed(OrderWriteOperations.Failure)

            /// 儲存完成，請容器按建立意圖更新選取
            ///
            /// - Parameters:
            ///   - id: 已寫入訂單編號
            ///   - isNewOrder: 是否新建資料列
            case saved(id: LedgerOrder.ID, isNewOrder: Bool)

            /// 合併已樂觀更新，請容器同步詳情與選取
            ///
            /// - Parameter id: 新合併訂單編號
            case merged(id: LedgerOrder.ID)

            /// 刪除完成，請容器清理詳情與選取
            ///
            /// - Parameter id: 已刪除編號
            case deleted(LedgerOrder.ID)
        }
    }

    // MARK: - Dependencies

    /// 訂單持久化的寫入入口
    @Dependency(\.orderService) private var orderService

    /// 新訂單完整識別碼的來源
    @Dependency(\.uuid) private var uuid

    // MARK: - Body

    /// 組合寫入請求與回應處理
    var body: some ReducerOf<Self> {
        Reduce(core)
    }
}

// MARK: - Private Method

private extension OrderWritesFeature {

    /// 執行父層請求，在成功回應的同一次更新套用共用資料
    ///
    /// - Parameters:
    ///   - state: 共用訂單狀態
    ///   - action: 寫入請求、回應或委派
    /// - Returns: 持久化效果或交給容器的結果
    func core(state: inout State, action: Action) -> Effect<Action> {
        let operations = OrderWriteOperations(orderService: orderService)
        switch action {
        case .delegate:
            return .none

        case .batchStatusChangeRequested(let orders, let status):
            guard status != .merged else {
                return .send(.delegate(.failed(.mergedStatusRejected)))
            }
            guard !orders.isEmpty else {
                return .none
            }
            let ids = orders.map(\.id)
            state.beginWrite(of: ids)
            return operations.updateStatus(of: orders, to: status) {
                .batchStatusResponse(ids: ids, result: $0)
            }

        case .batchStatusResponse(let ids, let result):
            return finishUpdate(of: ids, result: result, failure: .batchStatus, state: &state)

        case .cascadeRequested(let request):
            state.$orders.withLock {
                applyCascade(request, in: &$0)
            }
            return .none

        case .deleteRequested(let id):
            guard state.orders.contains(where: { $0.id == id }) else {
                return .none
            }
            state.beginWrite(of: [id])
            return operations.remove(id)

        case .deleteResponse(let id, .success):
            state.finishWrite(of: [id])
            // 重新讀取可能已經先把這筆移掉，仍要讓容器關閉詳情與表單
            if let index = state.orders.firstIndex(where: { $0.id == id }) {
                state.$orders.withLock {
                    _ = $0.remove(at: index)
                }
            }
            return .send(.delegate(.deleted(id)))

        case .deleteResponse(let id, .failure):
            state.finishWrite(of: [id])
            return .send(.delegate(.failed(.delete)))

        case .mergeResponse(let plan, let result):
            state.finishWrite(of: [plan.order.id] + plan.sourceIDs)
            state.pendingMergeCount -= 1
            guard case .failure(let error) = result else {
                return .none
            }
            state.$orders.withLock {
                plan.rollback(&$0)
            }
            return reject(error, ids: plan.sourceIDs, failure: .merge, state: &state)

        case .receiptResponse(let id, let result):
            return finishUpdate(of: [id], result: result, failure: .receipt, state: &state)

        case .receiptToggleRequested(let id, let status):
            guard let order = state.orders.first(where: { $0.id == id }),
                  order.paymentReceiptStatus != status else {
                return .none
            }
            state.beginWrite(of: [id])
            return operations.updateReceiptStatus(of: SeenOrder(order), to: status)

        case .saveRequested(let edit):
            return saveDraft(edit, state: &state, operations: operations)

        case .saveResponse(let draft, .success):
            state.finishWrite(of: [draft.order.id])
            return applySavedDraft(draft, state: &state)

        case .saveResponse(let draft, .failure(let error)):
            state.finishWrite(of: [draft.order.id])
            return reject(error, ids: [draft.order.id], failure: .save, state: &state)

        case .statusChangeRequested(let id, let status):
            guard status != .merged else {
                return .send(.delegate(.failed(.mergedStatusRejected)))
            }
            guard let order = state.orders.first(where: { $0.id == id }),
                  order.status != status else {
                return .none
            }
            state.beginWrite(of: [id])
            return operations.updateStatus(of: [SeenOrder(order)], to: status) {
                .statusResponse(id: id, result: $0)
            }

        case .statusResponse(let id, let result):
            return finishUpdate(of: [id], result: result, failure: .status, state: &state)

        case .storedOrdersApplyRequested(let updatedOrders):
            // 編號重複時以後面的為準
            let updatedByID = Dictionary(updatedOrders.map { ($0.id, $0) }) { _, latest in latest }
            state.$orders.withLock {
                $0 = $0.map {
                    updatedByID[$0.id] ?? $0
                }
            }
            return .none
        }
    }

    /// 套用只更新單一欄位的結果
    ///
    /// - Parameters:
    ///   - ids: 這次寫入的訂單編號
    ///   - result: 更新後的訂單或失敗原因
    ///   - failure: 寫入失敗時交給容器的原因
    ///   - state: 共用訂單狀態，就地更新
    /// - Returns: 有訂單已經刪除或寫入失敗時，交給容器的結果
    func finishUpdate(
        of ids: [LedgerOrder.ID],
        result: Result<[LedgerOrder], OrderError>,
        failure: OrderWriteOperations.Failure,
        state: inout State
    ) -> Effect<Action> {
        state.finishWrite(of: ids)
        switch result {
        case .success(let updatedOrders):
            let removedIDs = state.replaceOrders(ids, with: updatedOrders)
            guard !updatedOrders.isEmpty else {
                // 要更新的訂單全部已經刪除，這次沒有寫入任何內容
                return .send(.delegate(.failed(.conflict(isDeleted: true))))
            }
            return .merge(removedIDs.map { .send(.delegate(.deleted($0))) })

        case .failure(let error):
            return reject(error, ids: ids, failure: failure, state: &state)
        }
    }

    /// 處理沒有寫入的操作；訂單已經在別處改過時，先換成目前保存的內容
    ///
    /// - Parameters:
    ///   - error: 失敗原因
    ///   - ids: 這次寫入的訂單編號
    ///   - failure: 不是內容過期時交給容器的原因
    ///   - state: 共用訂單狀態，就地更新
    /// - Returns: 交給容器的失敗
    func reject(
        _ error: OrderError,
        ids: [LedgerOrder.ID],
        failure: OrderWriteOperations.Failure,
        state: inout State
    ) -> Effect<Action> {
        let isDeleted: Bool
        switch error {
        case .conflict(let current):
            isDeleted = current == nil
            _ = state.replaceOrders(ids, with: current.map { [$0] } ?? [])

        case .statusConflict(let current):
            // 已經刪除的訂單不會造成衝突，原因一定是有訂單被合併
            isDeleted = false
            _ = state.replaceOrders(ids, with: current)

        case .mergeSourcesChanged(let current):
            isDeleted = current.count < ids.count
            _ = state.replaceOrders(ids, with: current)

        case .identifierCollision, .storage:
            return .send(.delegate(.failed(failure)))
        }
        return .send(.delegate(.failed(.conflict(isDeleted: isDeleted))))
    }

    /// 依調整種類更新訂單，不執行持久化或寫入共用引用
    ///
    /// - Parameters:
    ///   - request: 開團或主檔的調整請求
    ///   - orders: 寫入子層鎖定後提供的訂單
    func applyCascade(_ request: OrdersCascadeRequest, in orders: inout [LedgerOrder]) {
        switch request {
        case .campaignDeleted(let name):
            let deletedName = trimmedName(name)
            guard !deletedName.isEmpty else {
                return
            }
            orders = orders.map { order in
                guard order.campaignNames.contains(deletedName) else {
                    return order
                }
                return order.removingCampaign(deletedName)
            }

        case .campaignRenamed(let from, let to):
            guard let rename = normalizedRename(from: from, to: to) else {
                return
            }
            orders = orders.map { order in
                guard order.campaignNames.contains(rename.oldName) else {
                    return order
                }
                return order.renamingCampaign(from: rename.oldName, to: rename.newName)
            }

        case .lookupItemRenamed(let kind, let rename):
            guard let normalized = normalizedRename(from: rename.oldName, to: rename.newName) else {
                return
            }
            orders = orders.map { order in
                guard kind.isReferenced(by: order, name: normalized.oldName) else {
                    return order
                }
                return kind.renamingReference(
                    in: order,
                    from: normalized.oldName,
                    to: normalized.newName
                )
            }
        }
    }

    /// 去掉業務名稱的頭尾空白與換行
    ///
    /// - Parameter name: 待正規化的名稱
    /// - Returns: 去除頭尾空白後的名稱
    func trimmedName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 只接受兩端非空且不同的改名，並正規化頭尾空白
    ///
    /// - Parameters:
    ///   - oldName: 原名稱
    ///   - newName: 新名稱
    /// - Returns: 合法的改名；任一端空白或名稱相同時為 `nil`
    func normalizedRename(from oldName: String, to newName: String) -> LookupItemRename? {
        let trimmedOldName = trimmedName(oldName)
        let trimmedNewName = trimmedName(newName)
        guard !trimmedOldName.isEmpty,
              !trimmedNewName.isEmpty,
              trimmedOldName != trimmedNewName else {
            return nil
        }
        return LookupItemRename(oldName: trimmedOldName, newName: trimmedNewName)
    }

    /// 依草稿解析合併或儲存意圖並寫入；合併時先在共用訂單上套用結果再落盤
    ///
    /// - Parameters:
    ///   - edit: 待寫入的表單快照，包含合併流程的來源訂單與照片
    ///   - state: 共用訂單狀態，合併時就地更新
    ///   - operations: 寫入操作入口
    /// - Returns: 寫入的 Effect；合併時先送出合併完成的委派
    func saveDraft(
        _ edit: OrderEditFeature.State,
        state: inout State,
        operations: OrderWriteOperations
    ) -> Effect<Action> {
        if !edit.mergeSources.isEmpty {
            let plan = OrderMergeSavePlan(edit: edit, orders: state.orders) {
                uuid().uuidString
            }
            state.$orders.withLock { $0 = plan.updatedOrders }
            state.beginWrite(of: [plan.order.id] + plan.sourceIDs)
            state.pendingMergeCount += 1
            return .concatenate(
                .send(.delegate(.merged(id: plan.order.id))),
                operations.merge(plan)
            )
        }
        let draft = edit.draft.resolveWriteResult(
            original: edit.original,
            photos: edit.photos,
            mergeSources: [],
            paymentMethodFlags: edit.selectedPaymentMethodFlags
        ) {
            uuid().uuidString
        }
        state.beginWrite(of: [draft.order.id])
        return operations.save(draft)
    }

    /// 寫入成功後把結果套用到共用訂單，新建的訂單放在最前面，已經有相同編號時取代
    ///
    /// - Parameters:
    ///   - draft: 寫入意圖與已儲存的訂單
    ///   - state: 共用訂單狀態，就地更新
    /// - Returns: 交給容器的儲存完成委派
    func applySavedDraft(_ draft: OrderDraft.WriteResult, state: inout State) -> Effect<Action> {
        state.$orders.withLock {
            // 重新讀取可能已經先帶回新建的訂單
            if let index = $0.firstIndex(where: { $0.id == draft.order.id }) {
                $0[index] = draft.order
            } else if draft.isNewOrder {
                $0.insert(draft.order, at: 0)
            }
        }
        return .send(.delegate(.saved(id: draft.order.id, isNewOrder: draft.isNewOrder)))
    }
}
