//
//  CanonicalDecimalError.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

/// 正規化十進位字串的讀取錯誤
enum CanonicalDecimalError: Error, Equatable {

    /// 字串不是完整的十進位數字
    ///
    /// - Parameter text: 無法讀取的原始字串
    case malformed(String)
}
