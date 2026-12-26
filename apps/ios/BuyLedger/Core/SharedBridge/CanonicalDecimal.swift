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
        guard Self.isExactDecimal(text),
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

// MARK: - Private Method

private extension CanonicalDecimal {

    /// 檢查整個字串是不是十進位數字，而且有效數字不超過 38 位
    ///
    /// - Note: 整批讀取時每個金額都會檢查，正規表示式每次都要重新編譯，會占掉大部分的讀取時間
    /// - Parameter text: 要檢查的字串
    /// - Returns: 能精確表示時為 `true`
    static func isExactDecimal(_ text: String) -> Bool {
        let point = UInt8(ascii: ".")
        let zero = UInt8(ascii: "0")
        let digits = zero...UInt8(ascii: "9")
        let unsigned = text.utf8.first == UInt8(ascii: "-") ? text.utf8.dropFirst() : text.utf8[...]
        let parts = unsigned.split(separator: point, maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(digits.contains) }) else {
            return false
        }
        return parts.joined().drop { $0 == zero }.count <= 38
    }
}
