//
//  BackendRate.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// 後端回應中的一個匯率
///
/// 整段文字符合 `shared/backend-contract/README.md` 定義的寫法才轉換；`Decimal(string:)` 會接受只有開頭正確的文字
struct BackendRate: Equatable, Sendable {

    // MARK: - Properties

    /// 匯率的數值，一定大於 0
    let value: Decimal
}

// MARK: - Decodable

extension BackendRate: Decodable {

    /// 由 JSON 字串讀出匯率
    ///
    /// - Parameter decoder: 讀取這個值的 decoder
    /// - Throws: 不是字串，或文字不是契約定義的寫法時丟出 `DecodingError`
    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard text.wholeMatch(of: /(0|[1-9][0-9]{0,14})(\.[0-9]{1,20})?/) != nil,
              let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")),
              value > 0 else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "匯率的寫法不符合契約"
            )
        }
        self.init(value: value)
    }
}
