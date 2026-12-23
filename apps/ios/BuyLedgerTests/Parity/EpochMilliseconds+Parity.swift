//
//  EpochMilliseconds+Parity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

@testable import BuyLedger

// MARK: - Codable

extension EpochMilliseconds: @retroactive Codable {

    /// 由 JSON 整數讀出
    ///
    /// - Parameter decoder: 對照檔的 decoder
    /// - Throws: 欄位不是整數時拋出錯誤
    public init(from decoder: Decoder) throws(any Error) {
        let value = try decoder.singleValueContainer().decode(Int64.self)
        self.init(value)
    }

    /// 寫成 JSON 整數
    ///
    /// - Parameter encoder: 對照檔的 encoder
    /// - Throws: 寫入失敗時拋出錯誤
    public func encode(to encoder: Encoder) throws(any Error) {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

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
