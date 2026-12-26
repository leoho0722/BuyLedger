//
//  OrderService+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension OrderService {

    /// 每個操作都沒有指定，被呼叫就讓測試失敗
    static var unset: Self {
        Self(
            fetchOrders: UnsetOperation(name: "OrderService.fetchOrders").returning([]),
            createOrder: UnsetOperation(name: "OrderService.createOrder").returningNothing(),
            saveOrder: UnsetOperation(name: "OrderService.saveOrder").returningNothing(),
            fetchOrderPhotos: UnsetOperation(name: "OrderService.fetchOrderPhotos").returning([]),
            saveOrderPersistingPhotos: UnsetOperation(
                name: "OrderService.saveOrderPersistingPhotos"
            ).returningNothing(),
            updateStatus: UnsetOperation(name: "OrderService.updateStatus").returning([]),
            updateReceiptStatus: UnsetOperation(name: "OrderService.updateReceiptStatus")
                .returning([]),
            removeOrder: UnsetOperation(name: "OrderService.removeOrder").returningNothing(),
            mergeOrders: UnsetOperation(name: "OrderService.mergeOrders").returningNothing()
        )
    }
}

// MARK: - Internal Method

extension OrderService {

    /// 讓資料庫有這一筆訂單：已經存在時以目前內容為基底存檔，照片不變；不存在時連同照片新增
    ///
    /// - Parameter order: 要寫入的訂單
    /// - Throws: 讀取失敗時丟出 `PersistenceError`，寫入失敗時丟出 `OrderError`
    func upsertOrder(_ order: LedgerOrder) async throws {
        try await upsertOrders([order])
    }

    /// 依序讓資料庫有這些訂單，只讀一次目前的訂單
    ///
    /// - Parameter orders: 要寫入的訂單，已經存在的照片不變
    /// - Throws: 讀取失敗時丟出 `PersistenceError`，寫入失敗時丟出 `OrderError`
    func upsertOrders(_ orders: [LedgerOrder]) async throws {
        var storedOrders = Dictionary(
            try await fetchOrders().map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        for order in orders {
            if let stored = storedOrders[order.id] {
                try await saveOrder(order, stored)
            } else {
                try await createOrder(order)
            }
            storedOrders[order.id] = order
        }
    }

    /// 讓資料庫有這一筆訂單，照片也換成傳入的內容
    ///
    /// - Parameter order: 要寫入的訂單
    /// - Throws: 讀取失敗時丟出 `PersistenceError`，寫入失敗時丟出 `OrderError`
    func upsertOrderPersistingPhotos(_ order: LedgerOrder) async throws {
        if let stored = try await fetchOrders().first(where: { $0.id == order.id }) {
            try await saveOrderPersistingPhotos(order, stored)
        } else {
            try await createOrder(order)
        }
    }
}
