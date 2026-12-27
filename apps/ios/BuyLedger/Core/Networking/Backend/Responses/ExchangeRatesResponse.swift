//
//  ExchangeRatesResponse.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// `GET /v1/exchange-rates/{base}` 的回應；App 不使用的欄位不解碼，缺少時也不算失敗
struct ExchangeRatesResponse: Decodable, Sendable {

    // MARK: - Properties

    /// 基準幣別代碼
    let base: String

    /// 供應商公布匯率的時間 (Unix 秒)
    let updatedAt: Int64

    /// 匯率供應商的顯示名稱；後端沒有提供時為 `nil`
    let source: String?

    /// 各幣別代碼的匯率，表示 1 單位基準幣別可換多少
    let rates: [String: BackendRate]
}

// MARK: - Nested Types

extension ExchangeRatesResponse {

    /// 會讀取的欄位
    enum CodingKeys: String, CodingKey {

        /// 基準幣別代碼
        case base

        /// 供應商公布匯率的時間
        case updatedAt

        /// 匯率供應商的顯示名稱
        case source

        /// 各幣別的匯率
        case rates
    }
}

// MARK: - Internal Method

extension ExchangeRatesResponse {

    /// 轉成匯率快照
    ///
    /// - Parameter requestedBase: 請求的基準幣別
    /// - Returns: 同一份內容的快照
    /// - Throws: 回應的基準幣別和請求的不同，或公布時間超出合理範圍時丟出 `.decoding(underlying:)`
    func snapshot(requestedBase: CurrencyCode) throws(APIError) -> FxRateSnapshot {
        guard base == requestedBase.rawValue else {
            throw Self.contentError(at: .base, reason: "回應的基準幣別和請求的不同")
        }
        // 單位錯誤的時間換算成毫秒時可能超出 Int64，要在轉換之前擋下
        let date = Date(timeIntervalSince1970: TimeInterval(updatedAt))
        guard (Date.distantPast...Date.distantFuture).contains(date) else {
            throw Self.contentError(at: .updatedAt, reason: "匯率的公布時間超出合理範圍")
        }
        return FxRateSnapshot(
            date: date,
            base: requestedBase,
            rates: Dictionary(
                uniqueKeysWithValues: rates.map { (CurrencyCode(rawValue: $0.key), $0.value.value) }
            ),
            source: source
        )
    }
}

// MARK: - Private Method

private extension ExchangeRatesResponse {

    /// 建立格式正確、內容不能使用時的解析失敗
    ///
    /// - Parameters:
    ///   - key: 內容不能使用的欄位
    ///   - reason: 不能使用的原因
    /// - Returns: 底層為 `DecodingError` 的 `.decoding(underlying:)`
    static func contentError(at key: CodingKeys, reason: String) -> APIError {
        .decoding(
            underlying: DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: [key], debugDescription: reason)
            ) as NSError
        )
    }
}
