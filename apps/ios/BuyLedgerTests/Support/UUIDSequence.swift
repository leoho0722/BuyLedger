//
//  UUIDSequence.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 測試使用的識別碼，從 `UUID(0)` 開始依序加一
final class UUIDSequence: Sendable {

    // MARK: - Properties

    /// 下一個識別碼的數字
    private let nextNumber = LockedValue(0)
}

// MARK: - Internal Method

extension UUIDSequence {

    /// 產生下一個識別碼
    ///
    /// - Returns: 目前數字的識別碼
    func next() -> UUID {
        nextNumber.withValue { number in
            defer {
                number += 1
            }
            return UUID(number)
        }
    }
}
