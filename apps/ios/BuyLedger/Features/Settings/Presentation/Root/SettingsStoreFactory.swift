//
//  SettingsStoreFactory.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import ComposableArchitecture
import Foundation

/// 建立設定頁的共用 Store 與承接它的 handle
struct SettingsStoreFactory: Sendable {

    // MARK: - Properties

    /// 建立一個新的 handle，Store 建立時就讀取保存的偏好與可選幣別；在主執行緒呼叫
    ///
    /// - Parameter appVersion: 設定頁要呈現的 App 版本
    /// - Returns: 新的 handle，由移除元素的父層關閉
    var make: Make
}

// MARK: - Init

extension SettingsStoreFactory {

    /// 以共用物件建立正式的工廠
    ///
    /// - Parameters:
    ///   - environment: App 的共用物件
    ///   - locale: 目前系統語言，系統驗證對話框的理由文字使用它，不使用 App 的語言偏好
    init(environment: KotlinReference<SharedEnvironment>, locale: Locale) {
        self.init(make: { appVersion in
            // 由 reducer 呼叫，reducer 在主執行緒執行但沒有標記 actor
            MainActor.assumeIsolated {
                let facade = environment.object.makeSettingsStore(
                    authenticationReason: AppLanguage.resolve(
                        "settings.preference.label.authenticateUnlockApp",
                        locale: locale
                    ),
                    appVersion: appVersion,
                    // App 啟動時一定建立遷移引擎，狀態頁一定有內容
                    showsMigrationStatusEntry: true
                )
                return SharedStoreHandle(source: Self.source(of: facade))
            }
        })
    }
}

// MARK: - Nested Types

extension SettingsStoreFactory {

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
    typealias Make = @Sendable (_ appVersion: String) -> Handle
}

// MARK: - DependencyKey

extension SettingsStoreFactory: DependencyKey {

    // 沒有宣告 `testValue`：測試沒有覆寫就取用時，預設實作回報問題

    /// 正式 App 以共用物件建立 Store
    ///
    /// - Note: 必須是 computed property，測試才能用 `withDependencies` 換掉共用物件
    static var liveValue: Self {
        @Dependency(\.sharedEnvironment) var environment
        @Dependency(\.locale) var locale
        guard let environment else {
            fatalError(
                "sharedEnvironment must be injected before SettingsStoreFactory.liveValue."
            )
        }
        return Self(environment: environment, locale: locale)
    }

    #if DEBUG

    /// Preview 顯示固定的偏好，不建立 Store 也不讀寫 `UserDefaults`
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "SettingsStoreFactory.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(make: { appVersion in
            MainActor.assumeIsolated {
                var viewState = SettingsViewState.sample
                viewState.appVersion = appVersion
                return Handle(fixed: viewState)
            }
        })
    }

    #endif
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 供父功能放入設定頁元素時建立 Store
    var settingsStoreFactory: SettingsStoreFactory {
        get { self[SettingsStoreFactory.self] }
        set { self[SettingsStoreFactory.self] = newValue }
    }
}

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
