//
//  InsightsStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立分析頁的共用 Store 與承接它的 handle
struct InsightsStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取帳本；在主執行緒呼叫
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension InsightsStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(make: {
            // 由 Coordinator 在主執行緒呼叫，`Make` 沒有標記 actor
            MainActor.assumeIsolated {
                SharedStoreHandle(
                    source: Self.source(of: environment.object.makeInsightsStore())
                )
            }
        })
    }
}

// MARK: - Nested Types

extension InsightsStoreFactory {

    /// 分析頁的 handle 型別
    typealias Handle = SharedStoreHandle<
        InsightsViewState,
        any SharedPresentation.insights.InsightsIntent,
        InsightsViewOutput
    >

    /// 分析頁宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        InsightsViewState,
        any SharedPresentation.insights.InsightsIntent,
        InsightsViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension InsightsStoreFactory {

    /// Preview 顯示固定的分析內容，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "InsightsStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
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

private extension InsightsStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 分析頁的共用 Store
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.insights.InsightsStoreFacade
    ) -> Source {
        let reader = SharedFieldReader(screenName: "分析頁")
        return Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { InsightsViewState($0, reader: reader) },
            send: { facade.send(intent: $0) },
            takeOutputs: {
                facade.takeOutputs().map { InsightsViewOutput($0) }
            },
            close: { facade.close() }
        )
    }
}
