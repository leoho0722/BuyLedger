//
//  OrdersStoreFactories.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared

/// 訂單分頁各畫面建立共用 Store 的工廠，由 `OrdersCoordinator` 取用
struct OrdersStoreFactories: Sendable {

    // MARK: - Properties

    /// 訂單清單
    var orderList: OrderListStoreFactory

    /// 訂單詳情
    var orderDetail: OrderDetailStoreFactory

    /// 訂單表單
    var orderEdit: OrderEditStoreFactory

    /// 合併候選與照片挑選
    var orderMerge: OrderMergeStoreFactory

    /// AI 商品明細摘要
    var aiSummary: AISummaryStoreFactory
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension OrdersStoreFactories {

    /// 以共用物件建立正式使用的一組，每個畫面都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            orderList: OrderListStoreFactory(environment: environment),
            orderDetail: OrderDetailStoreFactory(environment: environment),
            orderEdit: OrderEditStoreFactory(environment: environment),
            orderMerge: OrderMergeStoreFactory(environment: environment),
            aiSummary: AISummaryStoreFactory(environment: environment)
        )
    }
}

// MARK: - Computed Properties

#if DEBUG

extension OrdersStoreFactories {

    /// Preview 使用的一組，每個畫面都是固定內容
    static var previewValue: Self {
        Self(
            orderList: .previewValue,
            orderDetail: .previewValue,
            orderEdit: .previewValue,
            orderMerge: .previewValue,
            aiSummary: .previewValue
        )
    }
}

#endif
