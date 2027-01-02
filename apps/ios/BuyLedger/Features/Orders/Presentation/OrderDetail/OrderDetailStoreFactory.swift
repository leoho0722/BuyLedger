//
//  OrderDetailStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立訂單詳情的共用 Store 與承接它的 handle
struct OrderDetailStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取訂單
    ///
    /// - Parameter orderID: 要顯示詳情的訂單編號
    /// - Returns: 新的 handle，由移除詳情的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension OrderDetailStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: { orderID in
                SharedStoreHandle(
                    source: Source(environment.object.makeOrderDetailStore(orderId: orderID))
                )
            }
        )
    }
}

private extension OrderDetailStoreFactory.Source {

    /// 把共用 Store 的成員接成宿主的入口
    ///
    /// - Parameter store: 訂單詳情的共用 Store
    init(_ store: SharedPresentation.orderdetail.OrderDetailStore) {
        let reader = SharedFieldReader(screenName: "訂單詳情")
        self.init(
            state: store.state,
            outputSequence: store.outputSequence,
            currentState: {
                store.currentState()
            },
            makeViewState: {
                OrderDetailViewState($0, reader: reader)
            },
            send: { store.send(intent: $0) },
            takeOutputs: {
                store.takeOutputs().map { OrderDetailViewOutput($0) }
            },
            close: { store.close() }
        )
    }
}

// MARK: - Nested Types

extension OrderDetailStoreFactory {

    /// 訂單詳情的 handle 型別
    typealias Handle = SharedStoreHandle<
        OrderDetailViewState,
        any SharedPresentation.orderdetail.OrderDetailIntent,
        OrderDetailViewOutput
    >

    /// 訂單詳情宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        OrderDetailViewState,
        any SharedPresentation.orderdetail.OrderDetailIntent,
        OrderDetailViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable (_ orderID: LedgerOrder.ID) -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension OrderDetailStoreFactory {

    /// Preview 顯示固定的訂單詳情，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "OrderDetailStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            make: { _ in Handle(fixed: .sample) }
        )
    }
}

#endif
