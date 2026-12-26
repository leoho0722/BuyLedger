//
//  UnsetAppConfigurationStore.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// 沒有指定讀取結果的 App 設定來源，被呼叫就讓測試失敗
struct UnsetAppConfigurationStore {}

// MARK: - AppConfigurationStoreProtocol

extension UnsetAppConfigurationStore: AppConfigurationStoreProtocol {

    /// 讀取設定，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameter key: `Info.plist` 中的設定 `key`
    /// - Returns: 佔位的 `nil`
    func string(forKey key: String) -> String? {
        UnsetOperation(name: "AppConfigurationStoreProtocol.string").reportCall(arguments: key)
        return nil
    }
}
