//
//  TestContainerCreationLock.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/26.
//

import Synchronization

/// 將測試中的 SwiftData 容器建立動作依序執行
struct TestContainerCreationLock {

    // MARK: - Properties

    /// 所有測試共用的容器建立鎖；每個實例都要取得同一個鎖，所以不能是 instance 屬性
    private static let lock = Mutex(())
}

// MARK: - Internal Method

extension TestContainerCreationLock {

    /// 在共用互斥鎖內執行同步容器建立
    ///
    /// - Parameter operation: 建立容器的同步操作
    /// - Returns: 建立操作的結果
    /// - Throws: 原樣丟出 `operation` 的 `Failure`
    /// - Note: 不使用 `LockedValue`，因為它要求回傳值符合 `Sendable`
    func withLock<Value, Failure: Error>(
        _ operation: () throws(Failure) -> Value
    ) throws(Failure) -> Value {
        try Self.lock.withLock { _ throws(Failure) in
            try operation()
        }
    }
}
