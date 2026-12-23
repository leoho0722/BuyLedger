//
//  CanonicalDecimal.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

/// 金額、費率與比例，以正規化十進位字串讀寫
///
/// - Note: 小數點固定為 `.`，負數前綴 `-`，不用指數與千分位，去掉小數尾端的 0，零與負零都是 `0`
struct CanonicalDecimal: Equatable, Sendable {

    // MARK: - Properties

    /// 字串代表的數值
    let value: Decimal

    // MARK: - Init

    /// 以數值建立
    ///
    /// - Parameter value: 要寫成字串的數值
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
}
