//
//  UnsetUserDefaultsStore.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// 每個操作都沒有指定的偏好儲存，被呼叫就讓測試失敗
struct UnsetUserDefaultsStore {}

// MARK: - UserDefaultsStoreProtocol

extension UnsetUserDefaultsStore: UserDefaultsStoreProtocol {

    /// 讀取字串值，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameter key: 要讀取的偏好 `key`
    /// - Returns: 佔位的 `nil`
    func string(forKey key: String) -> String? {
        UnsetOperation(name: "UserDefaultsStoreProtocol.string").reportCall(arguments: key)
        return nil
    }

    /// 讀取浮點數值，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameter key: 要讀取的偏好 `key`
    /// - Returns: 佔位的 `0`
    func double(forKey key: String) -> Double {
        UnsetOperation(name: "UserDefaultsStoreProtocol.double").reportCall(arguments: key)
        return 0
    }

    /// 讀取布林值，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameter key: 要讀取的偏好 `key`
    /// - Returns: 佔位的 `false`
    func bool(forKey key: String) -> Bool {
        UnsetOperation(name: "UserDefaultsStoreProtocol.bool").reportCall(arguments: key)
        return false
    }

    /// 確認是否已有儲存值，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameter key: 要讀取的偏好 `key`
    /// - Returns: 佔位的 `false`
    func hasValue(forKey key: String) -> Bool {
        UnsetOperation(name: "UserDefaultsStoreProtocol.hasValue").reportCall(arguments: key)
        return false
    }

    /// 儲存字串值，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameters:
    ///   - value: 要儲存的值
    ///   - key: 對應的偏好 `key`
    func set(_ value: String, forKey key: String) {
        UnsetOperation(name: "UserDefaultsStoreProtocol.set").reportCall(arguments: (value, key))
    }

    /// 儲存浮點數值，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameters:
    ///   - value: 要儲存的值
    ///   - key: 對應的偏好 `key`
    func set(_ value: Double, forKey key: String) {
        UnsetOperation(name: "UserDefaultsStoreProtocol.set").reportCall(arguments: (value, key))
    }

    /// 儲存布林值，沒有指定，被呼叫就讓測試失敗
    ///
    /// - Parameters:
    ///   - value: 要儲存的值
    ///   - key: 對應的偏好 `key`
    func set(_ value: Bool, forKey key: String) {
        UnsetOperation(name: "UserDefaultsStoreProtocol.set").reportCall(arguments: (value, key))
    }
}
