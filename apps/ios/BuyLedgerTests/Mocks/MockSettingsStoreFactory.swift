//
//  MockSettingsStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 設定頁 Store 工廠的替身，另外記下建立時的版本，handle 顯示固定的偏好
@MainActor
final class MockSettingsStoreFactory: MockStoreFactory<
    SettingsViewState,
    any SharedPresentation.settings.SettingsIntent,
    SettingsViewOutput
> {

    // MARK: - Properties

    /// 建立各 handle 時收到的 App 版本，順序和 `handles` 相同
    private(set) var appVersions: [String] = []
}

// MARK: - Computed Properties

extension MockSettingsStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: SettingsStoreFactory {
        SettingsStoreFactory(make: { appVersion in
            MainActor.assumeIsolated {
                self.makeHandle(appVersion: appVersion)
            }
        })
    }
}

// MARK: - Internal Method

extension MockSettingsStoreFactory {

    /// 建立一個顯示固定偏好的 handle
    ///
    /// - Parameter appVersion: 設定頁要呈現的 App 版本
    /// - Returns: 新的 handle
    func makeHandle(appVersion: String = "1.7.0") -> Handle {
        var viewState = SettingsViewState.sample
        viewState.appVersion = appVersion
        appVersions.append(appVersion)
        return makeHandle(showing: viewState)
    }

    /// 建立一個設定頁的導覽元素
    ///
    /// - Returns: 持有新 handle 的導覽元素
    func makeElement() -> MoreFeature.Path.State {
        .settings(MoreFeature.SettingsElement.State(handle: makeHandle()))
    }
}
