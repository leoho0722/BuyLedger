//
//  BLUITestIdentifierSequence.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

#if DEBUG

import Foundation
import Synchronization

/// UI 測試使用的識別碼，從 `00000000-0000-0000-0000-000000000000` 開始依序加一，每次啟動都相同
final class BLUITestIdentifierSequence: Sendable {

    // MARK: - Properties

    /// 下一個識別碼的數值
    private let nextValue = Mutex<UInt64>(0)
}

// MARK: - Internal Method

extension BLUITestIdentifierSequence {

    /// 產生下一個識別碼
    ///
    /// - Returns: 最後八個位元組是目前數值的識別碼
    func next() -> UUID {
        let value = nextValue.withLock {
            let value = $0
            $0 += 1
            return value
        }
        return withUnsafeBytes(of: value.bigEndian) { bytes in
            UUID(
                uuid: (
                    0, 0, 0, 0, 0, 0, 0, 0,
                    bytes[0], bytes[1], bytes[2], bytes[3],
                    bytes[4], bytes[5], bytes[6], bytes[7]
                )
            )
        }
    }
}

#endif
