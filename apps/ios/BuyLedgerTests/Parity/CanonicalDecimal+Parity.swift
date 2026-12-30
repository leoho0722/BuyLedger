//
//  CanonicalDecimal+Parity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

@testable import BuyLedger

// MARK: - Computed Properties

extension CanonicalDecimal {

    /// 小數點左側的位數，不含負號
    var integerDigitCount: Int {
        text.trimmingPrefix("-").prefix { $0 != "." }.count
    }

    /// 小數點右側的位數
    var fractionDigitCount: Int {
        text.split(separator: ".").dropFirst().first?.count ?? 0
    }
}

// MARK: - Codable

extension CanonicalDecimal: @retroactive Codable {

    /// 由 JSON 字串讀出
    ///
    /// - Parameter decoder: 對照檔的 decoder
    /// - Throws: 欄位不是字串，或字串不符合格式時拋出錯誤
    public init(from decoder: Decoder) throws(any Error) {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let parsed = CanonicalDecimal(parsing: text) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "「\(text)」不是正規化十進位字串"
            )
        }
        self = parsed
    }

    /// 寫成 JSON 字串
    ///
    /// - Parameter encoder: 對照檔的 encoder
    /// - Throws: 寫入失敗時拋出錯誤
    public func encode(to encoder: Encoder) throws(any Error) {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}

// MARK: - ExpressibleByIntegerLiteral

extension CanonicalDecimal: @retroactive ExpressibleByIntegerLiteral {

    /// 以整數字面值建立案例輸入
    ///
    /// - Parameter value: 整數
    public init(integerLiteral value: Int) {
        self.init(Decimal(value))
    }
}

// MARK: - ExpressibleByStringLiteral

extension CanonicalDecimal: @retroactive ExpressibleByStringLiteral {

    /// 以字串字面值建立案例輸入，避免浮點字面值的誤差
    ///
    /// - Parameter value: 十進位字串；不符合格式時記錄測試問題並視為 0
    public init(stringLiteral value: String) {
        guard let parsed = CanonicalDecimal(parsing: value) else {
            Issue.record("「\(value)」不是正規化十進位字串")
            self.init(0)
            return
        }
        self = parsed
    }
}
