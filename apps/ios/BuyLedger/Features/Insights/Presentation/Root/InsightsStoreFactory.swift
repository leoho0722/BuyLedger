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

    /// 建立一個新的 handle，Store 建立時就開始讀取帳本
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension InsightsStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: {
                SharedStoreHandle(source: Source(environment.object.makeInsightsStore()))
            }
        )
    }
}

private extension InsightsStoreFactory.Source {

    /// 把共用 Store 的成員接成宿主的入口
    ///
    /// - Parameter store: 分析頁的共用 Store
    init(_ store: SharedPresentation.insights.InsightsStore) {
        let reader = SharedFieldReader(screenName: "分析頁")
        self.init(
            state: store.state,
            outputSequence: store.outputSequence,
            currentState: {
                store.currentState()
            },
            makeViewState: { InsightsViewState($0, reader: reader) },
            send: { store.send(intent: $0) },
            takeOutputs: {
                store.takeOutputs().map { InsightsViewOutput($0) }
            },
            close: { store.close() }
        )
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
    typealias Make = @MainActor @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension InsightsStoreFactory {

    /// Preview 顯示固定的分析內容，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "InsightsStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            make: { Handle(fixed: .sample) }
        )
    }
}

#endif
