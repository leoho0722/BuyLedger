//
//  InMemoryPreferenceStorage.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime
import Synchronization

@testable import BuyLedger

/// 把偏好保存在記憶體的鍵值儲存，不讀寫 `UserDefaults`
final class InMemoryPreferenceStorage: KotlinBase, SharedCapabilities.PreferenceStorage {

    // MARK: - Properties

    /// 由鎖保護的偏好值
    private let values = Mutex<[String: any Sendable]>([:])

    /// 開始觀察外部變更時執行
    private let push: Push

    // MARK: - Init

    /// 指定開始觀察時送出的通知
    ///
    /// - Parameter push: 開始觀察時執行，預設不送出任何通知
    init(push: @escaping Push = { _ in }) {
        self.push = push
        super.init()
    }

    // MARK: - Internal Method

    /// 讀取字串
    ///
    /// - Parameter key: 鍵名
    /// - Returns: 保存的字串；沒有值時為 `nil`
    func string(key: String) -> String? {
        values.withLock { $0[key] as? String }
    }

    /// 讀取布林值
    ///
    /// - Parameter key: 鍵名
    /// - Returns: 保存的布林值；沒有值時為 `false`
    func boolean(key: String) -> Bool {
        values.withLock { $0[key] as? Bool } ?? false
    }

    /// 讀取浮點數
    ///
    /// - Parameter key: 鍵名
    /// - Returns: 保存的浮點數；沒有值時為 0
    func double(key: String) -> Double {
        values.withLock { $0[key] as? Double } ?? 0
    }

    /// 是否已經保存過值
    ///
    /// - Parameter key: 鍵名
    /// - Returns: 有值時為 `true`
    func hasValue(key: String) -> Bool {
        values.withLock { $0[key] != nil }
    }

    /// 保存字串
    ///
    /// - Parameters:
    ///   - key: 鍵名
    ///   - value: 要保存的字串
    func setString(key: String, value: String) {
        values.withLock { $0[key] = value }
    }

    /// 保存布林值
    ///
    /// - Parameters:
    ///   - key: 鍵名
    ///   - value: 要保存的布林值
    func setBoolean(key: String, value: Bool) {
        values.withLock { $0[key] = value }
    }

    /// 保存浮點數
    ///
    /// - Parameters:
    ///   - key: 鍵名
    ///   - value: 要保存的浮點數
    func setDouble(key: String, value: Double) {
        values.withLock { $0[key] = value }
    }

    /// 執行 `push` 後返回
    ///
    /// - Parameter emitter: 接收通知的物件
    func observeExternalChanges(
        emitter: any SharedCapabilities.PreferenceChangeEmitter
    ) async throws {
        push(emitter)
    }
}

// MARK: - Nested Types

extension InMemoryPreferenceStorage {

    /// 開始觀察時執行的動作
    ///
    /// - Parameter emitter: 接收通知的物件
    typealias Push = @Sendable (_ emitter: any SharedCapabilities.PreferenceChangeEmitter) -> Void
}
