//
//  FxStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立匯率頁的共用 Store 與承接它的 handle
struct FxStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始讀取匯率
    ///
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension FxStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            make: {
                SharedStoreHandle(source: Source(environment.object.makeFxStore()))
            }
        )
    }
}

private extension FxStoreFactory.Source {

    /// 把共用 Store 的成員接成宿主的入口
    ///
    /// - Parameter store: 匯率頁的共用 Store
    init(_ store: SharedPresentation.fx.FxStore) {
        let reader = SharedFieldReader(screenName: "匯率頁")
        self.init(
            state: store.state,
            outputSequence: store.outputSequence,
            currentState: {
                store.currentState()
            },
            makeViewState: { FxViewState($0, reader: reader) },
            send: { store.send(intent: $0) },
            // 共用模組的匯率頁沒有輸出
            takeOutputs: { [] },
            close: { store.close() }
        )
    }
}

// MARK: - Nested Types

extension FxStoreFactory {

    /// 匯率頁的 handle 型別，這一頁沒有交給父層的輸出
    typealias Handle = SharedStoreHandle<
        FxViewState,
        any SharedPresentation.fx.FxIntent,
        Never
    >

    /// 匯率頁的宿主型別
    typealias Host = SharedStoreHost<
        FxViewState,
        any SharedPresentation.fx.FxIntent,
        Never
    >

    /// 匯率頁宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        FxViewState,
        any SharedPresentation.fx.FxIntent,
        Never
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension FxStoreFactory {

    /// Preview 顯示固定的內容，不建立 Store 也不需要資料庫
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "FxStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            make: { Handle(fixed: .sample) }
        )
    }
}

#endif
