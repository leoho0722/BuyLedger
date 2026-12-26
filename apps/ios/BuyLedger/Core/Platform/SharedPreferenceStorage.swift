//
//  SharedPreferenceStorage.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime
import os

/// 以 `UserDefaultsStoreProtocol` 提供共用程式碼的偏好儲存
///
/// 鍵名、預設值與格式由共用程式碼決定，這裡只轉交原始值
final class SharedPreferenceStorage: KotlinBase, SharedCapabilities.PreferenceStorage {

    // MARK: - Properties

    /// 取用偏好儲存
    private let makeStore: MakeStore

    /// 收 `UserDefaults` 變更通知的通知中心
    private let notificationCenter: NotificationCenter

    // MARK: - Init

    /// 指定取用偏好儲存的方式與通知中心，建立時不取用儲存
    ///
    /// - Parameters:
    ///   - makeStore: 每次讀寫時取用偏好儲存
    ///   - notificationCenter: 收 `UserDefaults` 變更通知的通知中心
    init(makeStore: @escaping MakeStore, notificationCenter: NotificationCenter) {
        self.makeStore = makeStore
        self.notificationCenter = notificationCenter
        super.init()
    }

    // MARK: - Internal Method

    /// 讀取字串
    ///
    /// - Parameter key: 鍵名
    /// - Returns: 保存的字串；沒有值時為 `nil`
    func string(key: String) -> String? {
        makeStore().string(forKey: key)
    }

    /// 讀取布林值
    ///
    /// - Parameter key: 鍵名
    /// - Returns: 保存的布林值；沒有值時為 `false`
    func boolean(key: String) -> Bool {
        makeStore().bool(forKey: key)
    }

    /// 讀取浮點數
    ///
    /// - Parameter key: 鍵名
    /// - Returns: 保存的浮點數；沒有值時為 0
    func double(key: String) -> Double {
        makeStore().double(forKey: key)
    }

    /// 是否已經保存過值
    ///
    /// - Parameter key: 鍵名
    /// - Returns: 有值時為 `true`
    func hasValue(key: String) -> Bool {
        makeStore().hasValue(forKey: key)
    }

    /// 保存字串
    ///
    /// - Parameters:
    ///   - key: 鍵名
    ///   - value: 要保存的字串
    func setString(key: String, value: String) {
        makeStore().set(value, forKey: key)
    }

    /// 保存布林值
    ///
    /// - Parameters:
    ///   - key: 鍵名
    ///   - value: 要保存的布林值
    func setBoolean(key: String, value: Bool) {
        makeStore().set(value, forKey: key)
    }

    /// 保存浮點數
    ///
    /// - Parameters:
    ///   - key: 鍵名
    ///   - value: 要保存的浮點數
    func setDouble(key: String, value: Double) {
        makeStore().set(value, forKey: key)
    }

    /// 持續回報偏好可能改變，直到被取消
    ///
    /// - Parameter emitter: 接收通知的物件
    /// - Throws: 呼叫端被取消時丟出 `CancellationError`
    func observeExternalChanges(
        emitter: any SharedCapabilities.PreferenceChangeEmitter
    ) async throws {
        let changes = defaultsChanges()
        // 註冊後先送一次，讀取初值到開始觀察之間的變更才不會漏掉
        emitter.emit()
        for await _ in changes {
            emitter.emit()
        }
        try Task.checkCancellation()
    }
}

// MARK: - Nested Types

extension SharedPreferenceStorage {

    /// 取用偏好儲存
    ///
    /// - Returns: 目前使用的偏好儲存
    typealias MakeStore = @Sendable () -> any UserDefaultsStoreProtocol
}

// MARK: - Private Method

private extension SharedPreferenceStorage {

    /// 訂閱 `UserDefaults` 的變更通知，返回時已經註冊
    ///
    /// - Returns: 每次變更產生一個元素的串流，來不及處理的通知合併成一個
    func defaultsChanges() -> AsyncStream<Void> {
        let center = notificationCenter
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            // 需同步註冊，改用 `notifications(named:)` 無法確定何時開始接收
            let observer = OSAllocatedUnfairLock(
                uncheckedState: center.addObserver(
                    forName: UserDefaults.didChangeNotification,
                    object: nil,
                    queue: nil
                ) { _ in
                    continuation.yield(())
                }
            )
            continuation.onTermination = { _ in
                observer.withLockUnchecked {
                    center.removeObserver($0)
                }
            }
        }
    }
}
