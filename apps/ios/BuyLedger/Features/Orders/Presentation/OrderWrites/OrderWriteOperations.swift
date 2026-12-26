//
//  OrderWriteOperations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation

/// 以 reducer 已解析的訂單服務建立寫入效果，不持有或更新共用狀態
struct OrderWriteOperations: Sendable {

    // MARK: - Properties

    /// 訂單持久化入口
    let orderService: OrderService
}

// MARK: - Nested Types

extension OrderWriteOperations {

    /// 各操作交給容器呈現的原因
    enum Failure: Equatable, Sendable {

        /// 草稿儲存失敗
        case save

        /// 單筆狀態寫入失敗
        case status

        /// 批次狀態寫入失敗
        case batchStatus

        /// 收款狀態寫入失敗
        case receipt

        /// 刪除訂單失敗
        case delete

        /// 合併寫入失敗，已於寫入子層回復來源訂單
        case merge

        /// 訂單已經在別處改過，寫入子層已換成目前保存的內容
        ///
        /// - Parameter isDeleted: 訂單是否已經刪除
        case conflict(isDeleted: Bool)

        /// 新增主檔失敗
        ///
        /// - Parameter kind: 新增失敗的主檔種類
        case option(LookupKind)

        /// 已合併狀態只能由合併流程寫入
        case mergedStatusRejected

        /// 供容器呈現的既有本地化失敗訊息
        var message: LocalizedStringResource {
            switch self {
            case .save:
                return "orders.general.message.orderSavedTry"

            case .status, .mergedStatusRejected:
                return "orders.general.message.orderStatusUpdated"

            case .batchStatus:
                return "orders.general.message.batchStatusUpdate"

            case .receipt:
                return "orders.general.message.receiptStatusUpdated"

            case .delete:
                return "orders.general.message.orderDeletedTry"

            case .merge:
                return "orders.general.message.mergedOrderSaved"

            case .conflict(isDeleted: false):
                return "orders.general.message.orderChangedElsewhere"

            case .conflict(isDeleted: true):
                return "orders.general.message.orderNoLongerExists"

            case .option(.orderSource):
                return "orders.general.message.orderSourceAdded"

            case .option(.category):
                return "orders.general.message.categoryAddedTry"

            case .option(.paymentMethod):
                return "orders.general.message.paymentMethodAdded"

            case .option(.reconciliationStatus):
                return "orders.general.message.reconciliationStatusAdded"
            }
        }
    }
}

// MARK: - Internal Method

extension OrderWriteOperations {

    /// 只更新訂單狀態
    ///
    /// - Parameters:
    ///   - orders: 要更新的訂單與畫面上的狀態
    ///   - status: 目標狀態
    ///   - response: 操作專屬的結果事件
    /// - Returns: 一次寫入回應
    func updateStatus(
        of orders: [SeenOrder],
        to status: OrderStatus,
        response: @escaping @Sendable (
            Result<[LedgerOrder], OrderError>
        ) -> OrderWritesFeature.Action
    ) -> Effect<OrderWritesFeature.Action> {
        write(
            { () throws(OrderError) in
                try await orderService.updateStatus(orders, status)
            },
            response: response
        )
    }

    /// 只更新一筆訂單的收款狀態
    ///
    /// - Parameters:
    ///   - order: 要更新的訂單與畫面上的狀態
    ///   - status: 目標收款狀態
    /// - Returns: 一次寫入回應
    func updateReceiptStatus(
        of order: SeenOrder,
        to status: PaymentReceiptStatus
    ) -> Effect<OrderWritesFeature.Action> {
        write(
            { () throws(OrderError) in
                try await orderService.updateReceiptStatus(order, status)
            },
            response: { .receiptResponse(id: order.id, result: $0) }
        )
    }

    /// 先讀出目前保存的訂單再更新收款狀態；用在畫面上的訂單不是這份清單提供時
    ///
    /// - Parameters:
    ///   - id: 要更新的訂單編號
    ///   - status: 目標收款狀態
    /// - Returns: 一次寫入回應；訂單已經刪除時是衝突，已經是目標狀態時不寫入
    func updateStoredReceiptStatus(
        of id: LedgerOrder.ID,
        to status: PaymentReceiptStatus
    ) -> Effect<OrderWritesFeature.Action> {
        write(
            { () throws(OrderError) in
                let orders = try await OrderError.mapStorage { () throws(PersistenceError) in
                    try await orderService.fetchOrders()
                }
                guard let order = orders.first(where: { $0.id == id }) else {
                    throw .conflict(current: nil)
                }
                guard order.paymentReceiptStatus != status else {
                    return [order]
                }
                return try await orderService.updateReceiptStatus(SeenOrder(order), status)
            },
            response: { .receiptResponse(id: id, result: $0) }
        )
    }

    /// 刪除一筆訂單
    ///
    /// - Parameter id: 要刪除的訂單編號
    /// - Returns: 一次寫入回應
    func remove(_ id: LedgerOrder.ID) -> Effect<OrderWritesFeature.Action> {
        write(
            { () throws(PersistenceError) in
                try await orderService.removeOrder(id)
            },
            response: { .deleteResponse(id: id, result: $0) }
        )
    }

    /// 一次寫入合併結果與來源狀態
    ///
    /// - Parameter plan: 合併結果與來源訂單
    /// - Returns: 保留合併計畫的單一回應
    func merge(_ plan: OrderMergeSavePlan) -> Effect<OrderWritesFeature.Action> {
        write(
            { () throws(OrderError) in
                try await orderService.mergeOrders(plan.order, plan.sources)
            },
            response: { .mergeResponse(plan: plan, result: $0) }
        )
    }

    /// 依建立、更新與照片意圖寫入訂單
    ///
    /// - Parameter draft: reducer 解析後的寫入意圖
    /// - Returns: 一次存檔回應
    func save(_ draft: OrderDraft.WriteResult) -> Effect<OrderWritesFeature.Action> {
        write(
            { () throws(OrderError) in
                guard let base = draft.base else {
                    try await orderService.createOrder(draft.order)
                    return
                }
                if draft.shouldWritePhotos {
                    try await orderService.saveOrderPersistingPhotos(draft.order, base)
                } else {
                    try await orderService.saveOrder(draft.order, base)
                }
            },
            response: { .saveResponse(draft: draft, result: $0) }
        )
    }
}

// MARK: - Private Method

private extension OrderWriteOperations {

    /// 將每次持久化成功與失敗包成同一種回應
    ///
    /// - Parameters:
    ///   - operation: 此次持久化入口
    ///   - response: 操作專屬的結果事件
    /// - Returns: 只送出一次回應的寫入效果
    func write<Value: Sendable, Failure: Error>(
        _ operation: @escaping @Sendable () async throws(Failure) -> Value,
        response: @escaping @Sendable (Result<Value, Failure>) -> OrderWritesFeature.Action
    ) -> Effect<OrderWritesFeature.Action> {
        .run { send in
            do throws(Failure) {
                let value = try await operation()
                await send(response(.success(value)))
            } catch {
                await send(response(.failure(error)))
            }
        }
    }
}
