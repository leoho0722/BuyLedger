//
//  OrderMergeStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立合併流程的共用 Store 與承接它的 handle
struct OrderMergeStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取候選訂單
    ///
    /// - Parameter primaryID: 主訂單編號
    /// - Returns: 新的 handle，由移除合併流程的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension OrderMergeStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: { primaryID in
                SharedStoreHandle(
                    source: Source(environment.object.makeOrderMergeStore(primaryId: primaryID))
                )
            }
        )
    }
}

private extension OrderMergeStoreFactory.Source {

    /// 把共用 Store 的成員接成宿主的入口
    ///
    /// - Parameter store: 合併流程的共用 Store
    init(_ store: SharedPresentation.ordermerge.OrderMergeStore) {
        let reader = SharedFieldReader(screenName: "合併流程")
        self.init(
            state: store.state,
            outputSequence: store.outputSequence,
            currentState: {
                store.currentState()
            },
            makeViewState: {
                OrderMergeViewState($0, reader: reader)
            },
            send: { store.send(intent: $0) },
            takeOutputs: {
                store.takeOutputs().map { OrderMergeViewOutput($0) }
            },
            close: { store.close() }
        )
    }
}

// MARK: - Nested Types

extension OrderMergeStoreFactory {

    /// 合併流程的 handle 型別
    typealias Handle = SharedStoreHandle<
        OrderMergeViewState,
        any SharedPresentation.ordermerge.OrderMergeIntent,
        OrderMergeViewOutput
    >

    /// 合併流程的宿主型別
    typealias Host = SharedStoreHost<
        OrderMergeViewState,
        any SharedPresentation.ordermerge.OrderMergeIntent,
        OrderMergeViewOutput
    >

    /// 合併流程宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        OrderMergeViewState,
        any SharedPresentation.ordermerge.OrderMergeIntent,
        OrderMergeViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable (_ primaryID: LedgerOrder.ID) -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension OrderMergeStoreFactory {

    /// Preview 顯示固定的合併流程，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "OrderMergeStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            make: { _ in Handle(fixed: .sample) }
        )
    }
}

#endif
