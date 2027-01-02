//
//  EpochMilliseconds.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

/// 以 Unix epoch 起算的整數毫秒表示時間點
struct EpochMilliseconds: Comparable, Hashable, Sendable {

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

// MARK: - Internal Method

extension EpochMilliseconds {

    /// 改成晚於每一個指定的時間；裝置的時間可能往回調，先後順序仍要正確
    ///
    /// - Parameter times: 不可以早於或等於的時間
    /// - Returns: 原本就比較晚時不變，否則是其中最晚的加 1 毫秒
    func later(than times: [EpochMilliseconds]) -> Self {
        times.map { EpochMilliseconds($0.value + 1) }.reduce(self, max)
    }
}

// MARK: - Comparable

extension EpochMilliseconds {

    /// 依時間先後比較
    ///
    /// - Parameters:
    ///   - lhs: 左邊的時間
    ///   - rhs: 右邊的時間
    /// - Returns: 左邊較早時為 `true`
    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.value < rhs.value
    }
}

// MARK: - Codable

extension EpochMilliseconds: Codable {

    /// 由整數讀出
    ///
    /// - Parameter decoder: 內容是單一整數的 decoder
    /// - Throws: 內容不是整數時丟出錯誤
    init(from decoder: any Decoder) throws {
        value = try decoder.singleValueContainer().decode(Int64.self)
    }

    /// 寫成整數
    ///
    /// - Parameter encoder: 要寫入的 encoder
    /// - Throws: 寫入失敗時丟出錯誤
    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}
