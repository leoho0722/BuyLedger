//
//  SettingsStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation

/// 建立設定頁的共用 Store 與承接它的 handle
struct SettingsStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就讀取保存的偏好與可選幣別；在主執行緒呼叫
    ///
    /// - Parameter request: 設定頁要呈現的內容中，由 App 提供的部分
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension SettingsStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(make: { request in
            // 由 Coordinator 在主執行緒呼叫，`Make` 沒有標記 actor
            MainActor.assumeIsolated {
                let facade = environment.object.makeSettingsStore(
                    appVersion: request.appVersion,
                    legacyData: request.legacyData.sharedState
                )
                return SharedStoreHandle(source: Self.source(of: facade))
            }
        })
    }
}

// MARK: - Nested Types

extension SettingsStoreFactory {

    /// 建立 Store 時決定的內容，之後不會改變
    struct Request: Equatable, Sendable {

        /// 設定頁要呈現的 App 版本
        let appVersion: String

        /// 裝置上舊資料的狀態，沒有舊資料時不顯示資料遷移狀態頁的入口
        let legacyData: LegacyDataState
    }

    /// 設定頁的 handle 型別
    typealias Handle = SharedStoreHandle<
        SettingsViewState,
        any SharedPresentation.settings.SettingsIntent,
        SettingsViewOutput
    >

    /// 設定頁的宿主型別
    typealias Host = SharedStoreHost<
        SettingsViewState,
        any SharedPresentation.settings.SettingsIntent,
        SettingsViewOutput
    >

    /// 設定頁宿主的 Store 入口型別
    typealias Source = SharedStoreSource<
        SettingsViewState,
        any SharedPresentation.settings.SettingsIntent,
        SettingsViewOutput
    >

    /// `make` 的函式型別
    typealias Make = @Sendable (_ request: Request) -> Handle
}

// MARK: - Computed Properties

#if DEBUG

extension SettingsStoreFactory {

    /// Preview 顯示固定的偏好，不建立 Store 也不讀寫 `UserDefaults`
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "SettingsStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: { request in
            MainActor.assumeIsolated {
                var viewState = SettingsViewState.sample
                viewState.appVersion = request.appVersion
                viewState.showsMigrationStatusEntry = request.legacyData != .absent
                return Handle(fixed: viewState)
            }
        })
    }
}

#endif

// MARK: - Private Method

private extension SettingsStoreFactory {

    /// 把外觀類別的成員接成宿主的入口
    ///
    /// - Parameter facade: 設定頁的共用 Store
    /// - Returns: 宿主的入口
    @MainActor
    static func source(
        of facade: SharedPresentation.settings.SettingsStoreFacade
    ) -> Source {
        let reader = SharedFieldReader(screenName: "設定頁")
        return Source(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: {
                facade.currentState()
            },
            makeViewState: { SettingsViewState($0, reader: reader) },
            send: { facade.send(intent: $0) },
            takeOutputs: {
                facade.takeOutputs().map { SettingsViewOutput($0, reader: reader) }
            },
            close: { facade.close() }
        )
    }
}
