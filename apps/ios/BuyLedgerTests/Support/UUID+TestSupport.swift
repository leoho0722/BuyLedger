//
//  UUID+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

// MARK: - Init

extension UUID {

    /// 以數字建立固定的識別碼，前面補零，例如 `1` 是 `00000000-0000-0000-0000-000000000001`
    ///
    /// - Parameter number: 放在識別碼最後 8 個位元組的數字
    init(_ number: Int) {
        let bytes = withUnsafeBytes(of: UInt64(number).bigEndian) { Array($0) }
        self.init(
            uuid: (
                0, 0, 0, 0, 0, 0, 0, 0,
                bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7]
            )
        )
    }
}
