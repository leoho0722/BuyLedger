//
//  SharedEnvironmentKey.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import ComposableArchitecture

/// App 使用的共用物件；需要共用容器，沒有合理的預設值，由 App 啟動時注入
enum SharedEnvironmentKey: DependencyKey {

    /// 沒有注入時為 `nil`，Preview 與測試可以沒有；需要它的 `liveValue` 在取用時中止 App
    static var liveValue: KotlinReference<SharedEnvironment>? { nil }
}

// MARK: - DependencyValues

extension DependencyValues {

    /// App 使用的共用物件；沒有注入時的行為見 `SharedEnvironmentKey`
    var sharedEnvironment: KotlinReference<SharedEnvironment>? {
        get { self[SharedEnvironmentKey.self] }
        set { self[SharedEnvironmentKey.self] = newValue }
    }
}
