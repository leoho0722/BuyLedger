//
//  FxRateSnapshot.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/2.
//

import Foundation

/// 某個時間點的匯率快照
struct FxRateSnapshot: Equatable, Sendable {

    // MARK: - Properties

    /// 匯率時間
    let date: Date

    /// 計算匯率的基準幣別
    let base: CurrencyCode

    /// 各目標幣別的匯率，表示 1 單位基準幣別可換多少目標幣別
    let rates: [CurrencyCode: Decimal]

    /// 匯率供應商的顯示名稱；沒有提供時為 `nil`
    let source: String?
}

// MARK: - Computed Properties

extension FxRateSnapshot {

    /// Preview 與測試使用的預設匯率快照
    static var fallback: FxRateSnapshot {
        var rates: [CurrencyCode: Decimal] = [:]
        for (currency, rateToTWD) in [
            CurrencyCode.twd: Decimal(1),
            CurrencyCode.krw: Decimal(sign: .plus, exponent: -4, significand: 228),
            CurrencyCode.jpy: Decimal(sign: .plus, exponent: -4, significand: 2105),
            CurrencyCode.usd: Decimal(sign: .plus, exponent: -2, significand: 3245),
        ] where currency != CurrencyCode.twd {
            // 把「1 currency = X TWD」轉成「1 TWD = (1/X) currency」
            if rateToTWD > 0 {
                rates[currency] = Decimal(1) / rateToTWD
            }
        }
        rates[CurrencyCode.twd] = 1

        return FxRateSnapshot(
            date: Date(timeIntervalSince1970: 0),
            base: .twd,
            rates: rates,
            source: "Example Rates"
        )
    }
}
