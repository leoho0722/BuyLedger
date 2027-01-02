//
//  OrderListStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立訂單清單的共用 Store 與承接它的 handle
struct OrderListStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取訂單
    ///
    /// - Returns: 新的 handle，由持有清單的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension OrderListStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: {
                SharedStoreHandle(source: Source(environment.object.makeOrderListStore()))
            }
        )
    }
}

private extension OrderListStoreFactory.Source {

    /// 把共用 Store 的成員接成宿主的入口
    ///
    /// - Parameter store: 訂單清單的共用 Store
    init(_ store: SharedPresentation.orderlist.OrderListStore) {
        let reader = SharedFieldReader(screenName: "訂單清單")
        let rows = OrderListViewState.RowCache()
        self.init(
            state: store.state,
            outputSequence: store.outputSequence,
            currentState: {
                store.currentState()
            },
            makeViewState: { OrderListViewState($0, reader: reader, rows: rows) },
            send: { store.send(intent: $0) },
            takeOutputs: {
                store.takeOutputs().map { OrderListViewOutput($0) }
            },
            close: { store.close() }
        )
    }
}

// MARK: - Nested Types

extension OrderListStoreFactory {

    /// 訂單清單的 handle 型別
    typealias Handle = SharedStoreHandle<
        OrderListViewState,
        any SharedPresentation.orderlist.OrderListIntent,
        OrderListViewOutput
    >

    /// 訂單清單的宿主型別
    typealias Host = SharedStoreHost<
        OrderListViewState,
        any SharedPresentation.orderlist.OrderListIntent,
        OrderListViewOutput
    >

    /// 訂單清單宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        OrderListViewState,
        any SharedPresentation.orderlist.OrderListIntent,
        OrderListViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension OrderListStoreFactory {

    /// Preview 顯示固定的訂單清單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "OrderListStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            make: { Handle(fixed: .sample) }
        )
    }
}

#endif
