//
//  DashboardStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立總覽頁的共用 Store 與承接它的 handle
struct DashboardStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取帳本
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension DashboardStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: {
                SharedStoreHandle(source: Source(environment.object.makeDashboardStore()))
            }
        )
    }
}

private extension DashboardStoreFactory.Source {

    /// 把共用 Store 的成員接成宿主的入口
    ///
    /// - Parameter store: 總覽頁的共用 Store
    init(_ store: SharedPresentation.dashboard.DashboardStore) {
        let reader = SharedFieldReader(screenName: "總覽頁")
        self.init(
            state: store.state,
            outputSequence: store.outputSequence,
            currentState: {
                store.currentState()
            },
            makeViewState: { DashboardViewState($0, reader: reader) },
            send: { store.send(intent: $0) },
            takeOutputs: {
                store.takeOutputs().map { DashboardViewOutput($0) }
            },
            close: { store.close() }
        )
    }
}

// MARK: - Nested Types

extension DashboardStoreFactory {

    /// 總覽頁的 handle 型別
    typealias Handle = SharedStoreHandle<
        DashboardViewState,
        any SharedPresentation.dashboard.DashboardIntent,
        DashboardViewOutput
    >

    /// 總覽頁宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        DashboardViewState,
        any SharedPresentation.dashboard.DashboardIntent,
        DashboardViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension DashboardStoreFactory {

    /// Preview 顯示固定的總覽統計，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "DashboardStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            make: { Handle(fixed: .sample) }
        )
    }
}

#endif
