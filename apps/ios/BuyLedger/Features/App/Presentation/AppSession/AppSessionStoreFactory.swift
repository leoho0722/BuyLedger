//
//  AppSessionStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation

/// 建立 App 層級的共用 Store 與承接它的 handle，每次啟動只建立一個
struct AppSessionStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就開始啟動準備
    ///
    /// - Returns: 新的 handle，由 `AppSession` 持有到 App 結束
    var make: Make
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension AppSessionStoreFactory {

    /// 以共用物件建立正式的工廠，每次建立都使用同一個啟動準備
    ///
    /// - Parameters:
    ///   - environment: App 的共用物件
    ///   - preparer: 啟動準備的實作
    init(
        environment: KotlinReference<SharedEnvironment>,
        preparer: any SharedCapabilities.AppLaunchPreparer
    ) {
        let preparer = KotlinReference(preparer)
        self.init(
            make: {
                SharedStoreHandle(
                    source: Source(
                        environment.object.makeAppSessionStore(preparer: preparer.object)
                    )
                )
            }
        )
    }
}

private extension AppSessionStoreFactory.Source {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: App 層級的共用 Store
    init(_ facade: SharedPresentation.session.AppSessionStoreFacade) {
        let reader = SharedFieldReader(screenName: "啟動與鎖定")
        self.init(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { state in
                AppSessionViewState(state, reader: reader)
            },
            send: { intent in
                facade.send(intent: intent)
            },
            takeOutputs: { [] },
            close: { facade.close() }
        )
    }
}

// MARK: - Nested Types

extension AppSessionStoreFactory {

    /// App 層級的 handle 型別；共用 Store 沒有要交給上層的輸出
    typealias Handle = SharedStoreHandle<
        AppSessionViewState,
        any SharedPresentation.session.AppSessionIntent,
        Never
    >

    /// App 層級的宿主型別
    typealias Host = SharedStoreHost<
        AppSessionViewState,
        any SharedPresentation.session.AppSessionIntent,
        Never
    >

    /// App 層級宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        AppSessionViewState,
        any SharedPresentation.session.AppSessionIntent,
        Never
    >

    /// `make` 的函式型別
    typealias Make = @MainActor @Sendable () -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension AppSessionStoreFactory {

    /// Preview 的主內容固定可以出現，不建立 Store 也不執行啟動準備
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "AppSessionStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: { Handle(fixed: .sample) })
    }
}

#endif
