//
//  LockedValue.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Synchronization

/// 以鎖保護的值，讓替身的 closure 與測試本體在不同執行緒讀寫同一份內容
final class LockedValue<Value: Sendable>: Sendable {

    // MARK: - Properties

    /// 由鎖保護的內容
    private let storage: Mutex<Value>

    // MARK: - Init

    /// 以初始內容建立
    ///
    /// - Parameter value: 初始內容
    init(_ value: Value) {
        storage = Mutex(value)
    }
}

// MARK: - Computed Properties

extension LockedValue {

    /// 目前的內容
    var value: Value {
        storage.withLock { $0 }
    }
}

// MARK: - Internal Method

extension LockedValue {

    /// 在鎖內讀取並修改內容
    ///
    /// - Parameter operation: 對內容執行的操作
    /// - Returns: `operation` 的回傳值
    /// - Throws: 原樣丟出 `operation` 的 `Failure`
    func withValue<Output: Sendable, Failure: Error>(
        _ operation: (inout Value) throws(Failure) -> Output
    ) throws(Failure) -> Output {
        try storage.withLock { value throws(Failure) in
            try operation(&value)
        }
    }

    /// 換成新的內容
    ///
    /// - Parameter newValue: 新的內容
    func setValue(_ newValue: Value) {
        storage.withLock { $0 = newValue }
    }
}
