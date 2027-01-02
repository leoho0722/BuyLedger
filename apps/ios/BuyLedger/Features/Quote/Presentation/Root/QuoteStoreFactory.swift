//
//  QuoteStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立報價頁的共用 Store 與承接它的 handle
struct QuoteStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取主檔與匯率
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension QuoteStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: {
                SharedStoreHandle(source: Source(environment.object.makeQuoteStore()))
            }
        )
    }
}

private extension QuoteStoreFactory.Source {

    /// 把共用 Store 的成員接成宿主的入口
    ///
    /// - Parameter store: 報價頁的共用 Store
    init(_ store: SharedPresentation.quote.QuoteStore) {
        let reader = SharedFieldReader(screenName: "報價頁")
        self.init(
            state: store.state,
            outputSequence: store.outputSequence,
            currentState: {
                store.currentState()
            },
            makeViewState: { QuoteViewState($0, reader: reader) },
            send: { store.send(intent: $0) },
            // 共用模組的報價頁沒有輸出
            takeOutputs: { [] },
            close: { store.close() }
        )
    }
}

// MARK: - Nested Types

extension QuoteStoreFactory {

    /// 報價頁的 handle 型別，這一頁沒有交給父層的輸出
    typealias Handle = SharedStoreHandle<
        QuoteViewState,
        any SharedPresentation.quote.QuoteIntent,
        Never
    >

    /// 報價頁的宿主型別
    typealias Host = SharedStoreHost<
        QuoteViewState,
        any SharedPresentation.quote.QuoteIntent,
        Never
    >

    /// 報價頁宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        QuoteViewState,
        any SharedPresentation.quote.QuoteIntent,
        Never
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension QuoteStoreFactory {

    /// Preview 顯示固定的內容，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "QuoteStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            make: { Handle(fixed: .sample) }
        )
    }
}

#endif
