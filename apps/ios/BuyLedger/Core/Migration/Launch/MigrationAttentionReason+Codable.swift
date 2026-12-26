//
//  MigrationAttentionReason+Codable.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

// MARK: - Codable

/// 以 case 名稱編碼，只在同一次啟動內使用，不寫進檔案
extension MigrationAttentionReason: Codable {

    /// 由 case 名稱還原
    ///
    /// - Parameter decoder: 讀取名稱的來源
    /// - Throws: 內容不是字串，或不認得名稱時丟出 `DecodingError`
    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let name = try container.decode(String.self)
        guard let reason = Self.allCases.first(where: { "\($0)" == name }) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "不認得的遷移原因：\(name)"
            )
        }
        self = reason
    }

    /// 寫下 case 名稱
    ///
    /// - Parameter encoder: 寫入名稱的目的地
    /// - Throws: 目的地不能寫入時丟出 `EncodingError`
    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode("\(self)")
    }
}
