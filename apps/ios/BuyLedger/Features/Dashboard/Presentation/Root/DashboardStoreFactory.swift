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

    /// 建立一個新的 handle，Store 建立時就開始讀取帳本；在主執行緒呼叫
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension DashboardStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(make: {
            // 由 Coordinator 在主執行緒呼叫，`Make` 沒有標記 actor
            MainActor.assumeIsolated {
                SharedStoreHandle(
                    source: Self.source(of: environment.object.makeDashboardStore())
                )
            }
        })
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
    typealias Make = @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension DashboardStoreFactory {

    /// Preview 顯示固定的總覽統計，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "DashboardStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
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

private extension DashboardStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 總覽頁的共用 Store
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.dashboard.DashboardStoreFacade
    ) -> Source {
        let reader = SharedFieldReader(screenName: "總覽頁")
        return Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { DashboardViewState($0, reader: reader) },
            send: { facade.send(intent: $0) },
            takeOutputs: {
                facade.takeOutputs().map { DashboardViewOutput($0) }
            },
            close: { facade.close() }
        )
    }
}
