//
//  CanonicalDecimal.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation
import Testing

/// 對照檔內的金額、費率與比例，以正規化十進位字串讀寫
///
/// - Note: 小數點固定為 `.`，負數前綴 `-`，不用指數與千分位，去掉小數尾端的 0，零與負零都是 `0`
struct CanonicalDecimal: Equatable, Sendable {

    // MARK: - Properties

    /// 字串代表的數值
    let value: Decimal

    // MARK: - Init

    /// 以數值建立
    ///
    /// - Parameter value: 要寫進對照檔的數值
    init(_ value: Decimal) {
        self.value = value
    }

    /// 以十進位字串建立，整個字串都符合格式而且能精確表示才成功
    ///
    /// - Parameter text: 可帶一個 `-` 開頭、可帶一個 `.` 與其後數字的十進位字串
    /// - Throws: 字串不符合格式，或有效數字超過 38 位時拋出 `CanonicalDecimalError.malformed`
    init(parsing text: String) throws(CanonicalDecimalError) {
        // Decimal(string:) 會接受開頭能解析的部分 (「1,5」得 1)，也會捨去放不下的位數，所以先檢查整個字串
        guard text.wholeMatch(of: /-?[0-9]+(?:\.[0-9]+)?/) != nil,
              text.filter(\.isNumber).drop(while: { $0 == "0" }).count <= 38,
              let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) else {
            throw .malformed(text)
        }
        self.value = value
    }
}

// MARK: - Computed Properties

extension CanonicalDecimal {

    /// 正規化十進位字串，不受裝置語系影響
    var text: String {
        var compacted = value
        NSDecimalCompact(&compacted)
        return NSDecimalString(&compacted, Locale(identifier: "en_US_POSIX"))
    }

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

extension CanonicalDecimal: Codable {

    /// 由 JSON 字串讀出
    ///
    /// - Parameter decoder: 對照檔的 decoder
    /// - Throws: 欄位不是字串，或字串不符合格式時拋出錯誤
    init(from decoder: Decoder) throws(any Error) {
        let text = try decoder.singleValueContainer().decode(String.self)
        try self.init(parsing: text)
    }

    /// 寫成 JSON 字串
    ///
    /// - Parameter encoder: 對照檔的 encoder
    /// - Throws: 寫入失敗時拋出錯誤
    func encode(to encoder: Encoder) throws(any Error) {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}

// MARK: - ExpressibleByIntegerLiteral

extension CanonicalDecimal: ExpressibleByIntegerLiteral {

    /// 以整數字面值建立案例輸入
    ///
    /// - Parameter value: 整數
    init(integerLiteral value: Int) {
        self.init(Decimal(value))
    }
}

// MARK: - ExpressibleByStringLiteral

extension CanonicalDecimal: ExpressibleByStringLiteral {

    /// 以字串字面值建立案例輸入，避免浮點字面值的誤差
    ///
    /// - Parameter value: 十進位字串；不符合格式時記錄測試問題並視為 0
    init(stringLiteral value: String) {
        do {
            try self.init(parsing: value)
        } catch {
            Issue.record(error)
            self.init(0)
        }
    }
}
