//
//  EpochMilliseconds+Parity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

@testable import BuyLedger

// MARK: - ExpressibleByStringLiteral

extension EpochMilliseconds: @retroactive ExpressibleByStringLiteral {

    /// 以含毫秒與時差的 ISO 8601 字面值建立案例輸入，例如 `2026-04-01T00:00:00.000+08:00`
    ///
    /// - Parameter value: ISO 8601 字串；無法讀取時記錄測試問題並視為 0
    public init(stringLiteral value: String) {
        do {
            let style = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
            self.init(try Date(value, strategy: style))
        } catch {
            Issue.record(error)
            self.init(0)
        }
    }
}
