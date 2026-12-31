//
//  CustomersStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立客戶頁的共用 Store 與承接它的 handle
struct CustomersStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取訂單
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension CustomersStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: {
                SharedStoreHandle(source: Source(environment.object.makeCustomersStore()))
            }
        )
    }
}

private extension CustomersStoreFactory.Source {

    /// 把共用 Store 的成員接成宿主的入口
    ///
    /// - Parameter store: 客戶頁的共用 Store
    init(_ store: SharedPresentation.customers.CustomersStore) {
        let reader = SharedFieldReader(screenName: "客戶頁")
        self.init(
            state: store.state,
            outputSequence: store.outputSequence,
            currentState: {
                store.currentState()
            },
            makeViewState: { CustomersViewState($0, reader: reader) },
            send: { store.send(intent: $0) },
            takeOutputs: {
                store.takeOutputs().map { CustomersViewOutput($0) }
            },
            close: { store.close() }
        )
    }
}

// MARK: - Nested Types

extension CustomersStoreFactory {

    /// 客戶頁的 handle 型別
    typealias Handle = SharedStoreHandle<
        CustomersViewState,
        any SharedPresentation.customers.CustomersIntent,
        CustomersViewOutput
    >

    /// 客戶頁宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        CustomersViewState,
        any SharedPresentation.customers.CustomersIntent,
        CustomersViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension CustomersStoreFactory {

    /// Preview 顯示固定的客戶清單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "CustomersStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            make: { Handle(fixed: .sample) }
        )
    }
}

#endif
