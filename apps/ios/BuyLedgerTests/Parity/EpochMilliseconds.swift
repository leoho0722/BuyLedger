//
//  EpochMilliseconds.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation
import Testing

/// 對照檔內的時間點，以 Unix epoch 起算的整數毫秒讀寫
struct EpochMilliseconds: Equatable, Sendable {

    // MARK: - Properties

    /// 自 Unix epoch 起算的毫秒數
    let value: Int64

    // MARK: - Init

    /// 以毫秒數建立
    ///
    /// - Parameter value: 自 Unix epoch 起算的毫秒數
    init(_ value: Int64) {
        self.value = value
    }

    /// 以日期建立，不滿一毫秒的部分向下捨去
    ///
    /// - Parameter date: 要轉換的日期
    init(_ date: Date) {
        value = Int64((date.timeIntervalSince1970 * 1_000).rounded(.down))
    }
}

// MARK: - Computed Properties

extension EpochMilliseconds {

    /// 毫秒數代表的日期
    var date: Date {
        Date(timeIntervalSince1970: Double(value) / 1_000)
    }
}

// MARK: - Codable

extension EpochMilliseconds: Codable {

    /// 由 JSON 整數讀出
    ///
    /// - Parameter decoder: 對照檔的 decoder
    /// - Throws: 欄位不是整數時拋出錯誤
    init(from decoder: Decoder) throws(any Error) {
        value = try decoder.singleValueContainer().decode(Int64.self)
    }

    /// 寫成 JSON 整數
    ///
    /// - Parameter encoder: 對照檔的 encoder
    /// - Throws: 寫入失敗時拋出錯誤
    func encode(to encoder: Encoder) throws(any Error) {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

// MARK: - ExpressibleByStringLiteral

extension EpochMilliseconds: ExpressibleByStringLiteral {

    /// 以含毫秒與時差的 ISO 8601 字面值建立案例輸入，例如 `2026-04-01T00:00:00.000+08:00`
    ///
    /// - Parameter value: ISO 8601 字串；無法讀取時記錄測試問題並視為 0
    init(stringLiteral value: String) {
        do {
            let style = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
            self.init(try Date(value, strategy: style))
        } catch {
            Issue.record(error)
            self.init(0)
        }
    }
}
