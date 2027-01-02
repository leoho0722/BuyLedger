//
//  OrdersCoordinatorTestEnvironment.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 資料可以使用的訂單分頁，記下交給根 Coordinator 與平台的要求
///
/// 清單一開始列出全部範例訂單
@MainActor
struct OrdersCoordinatorTestEnvironment {

    // MARK: - Properties

    /// 各畫面的 Store 工廠替身
    let stores = MockAppStoreFactories()

    /// 受測的 Coordinator，已經建立清單的 Store
    let coordinator: OrdersCoordinator

    /// 記下 Coordinator 交給根層的目的地
    private let destinationLog = DestinationLog()

    // MARK: - Init

    /// 建立受測的 Coordinator
    init() {
        stores.orderList.initialViewState = .sample
        let destinationLog = destinationLog
        coordinator = OrdersCoordinator(
            factories: stores.factories.orders,
            photoService: .previewValue,
            photoLoader: OrderPhotoLoader(photosByHash: [:]),
            navigate: { destinationLog.append($0) }
        )
        coordinator.open()
    }
}

// MARK: - Nested Types

extension OrdersCoordinatorTestEnvironment {

    /// 清單的 Store 替身
    typealias ListStore = MockScreenStore<
        OrderListViewState,
        any SharedPresentation.orderlist.OrderListIntent,
        OrderListViewOutput
    >

    /// 共用模組開啟表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}

// MARK: - Computed Properties

extension OrdersCoordinatorTestEnvironment {

    /// 清單的 Store 替身
    var listStore: ListStore {
        stores.orderList.stores[0]
    }

    /// 交給根層的目的地，依順序
    var destinations: [AppDestination] {
        destinationLog.values
    }

    /// 清單列出的第一筆訂單
    var firstOrderID: LedgerOrder.ID {
        SampleLedger().orders[0].id
    }

    /// 清單列出的第二筆訂單
    var secondOrderID: LedgerOrder.ID {
        SampleLedger().orders[1].id
    }

    /// 清單不再列出第一筆訂單的內容
    var listWithoutFirstOrder: OrderListViewState {
        .makeSample(orders: Array(SampleLedger().orders.dropFirst()))
    }

    /// 新增訂單
    var newOrder: OrderFormSeed {
        OrderFormSeed(OrderEditSeed.New(campaignName: nil))
    }
}

// MARK: - Internal Method

extension OrdersCoordinatorTestEnvironment {

    /// 編輯既有的訂單
    ///
    /// - Parameter orderID: 訂單編號
    /// - Returns: 開啟表單的方式
    func editing(_ orderID: LedgerOrder.ID) -> OrderFormSeed {
        OrderFormSeed(OrderEditSeed.Existing(orderId: orderID))
    }

    /// 確認兩筆訂單合併後的內容
    ///
    /// - Returns: 開啟表單的方式
    func confirmingMerge() -> OrderFormSeed {
        OrderFormSeed(
            OrderEditSeed.Merge(
                primaryId: firstOrderID,
                secondaryId: secondOrderID,
                keptPhotoHashes: []
            )
        )
    }
}
