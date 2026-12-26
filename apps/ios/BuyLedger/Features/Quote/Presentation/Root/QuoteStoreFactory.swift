//
//  QuoteStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import ComposableArchitecture

/// 建立報價頁的共用 Store 與承接它的 handle
struct QuoteStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取主檔與匯率；在主執行緒呼叫
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension QuoteStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(make: {
            // 由 reducer 呼叫，reducer 在主執行緒執行但沒有標記 actor
            MainActor.assumeIsolated {
                SharedStoreHandle(source: Self.source(of: environment.object.makeQuoteStore()))
            }
        })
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
    typealias Make = @Sendable () -> Handle
}

// MARK: - DependencyKey

extension QuoteStoreFactory: DependencyKey {

    // 沒有宣告 `testValue`：測試沒有覆寫就取用時，預設實作回報問題

    /// 正式 App 以共用物件建立 Store
    ///
    /// - Note: 必須是 computed property，測試才能用 `withDependencies` 換掉共用物件
    static var liveValue: Self {
        @Dependency(\.sharedEnvironment) var environment
        guard let environment else {
            fatalError("sharedEnvironment must be injected before QuoteStoreFactory.liveValue.")
        }
        return Self(environment: environment)
    }

    #if DEBUG

    /// Preview 顯示固定的內容，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "QuoteStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: {
            MainActor.assumeIsolated {
                Handle(fixed: .sample)
            }
        })
    }

    #endif
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 供父功能放入報價頁元素時建立 Store
    var quoteStoreFactory: QuoteStoreFactory {
        get { self[QuoteStoreFactory.self] }
        set { self[QuoteStoreFactory.self] = newValue }
    }
}

// MARK: - Private Method

private extension QuoteStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 報價頁的共用 Store
    /// - Returns: 宿主的入口
    @MainActor
    static func source(of facade: SharedPresentation.quote.QuoteStoreFacade) -> Source {
        let reader = SharedFieldReader(screenName: "報價頁")
        return Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { QuoteViewState($0, reader: reader) },
            send: { facade.send(intent: $0) },
            // 共用模組的報價頁沒有輸出
            takeOutputs: { [] },
            close: { facade.close() }
        )
    }
}
