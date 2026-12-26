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

    /// 建立一個新的 handle，Store 建立時就開始讀取訂單；在主執行緒呼叫
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension CustomersStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(make: {
            // 由 Coordinator 在主執行緒呼叫，`Make` 沒有標記 actor
            MainActor.assumeIsolated {
                SharedStoreHandle(
                    source: Self.source(of: environment.object.makeCustomersStore())
                )
            }
        })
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
    typealias Make = @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension CustomersStoreFactory {

    /// Preview 顯示固定的客戶清單，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "CustomersStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: {
            MainActor.assumeIsolated {
                Handle(fixed: .sample)
            }
        })
    }
}

#endif

// MARK: - Private Method

private extension CustomersStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 客戶頁的共用 Store
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.customers.CustomersStoreFacade
    ) -> Source {
        let reader = SharedFieldReader(screenName: "客戶頁")
        return Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { CustomersViewState($0, reader: reader) },
            send: { facade.send(intent: $0) },
            takeOutputs: {
                facade.takeOutputs().map { CustomersViewOutput($0) }
            },
            close: { facade.close() }
        )
    }
}
