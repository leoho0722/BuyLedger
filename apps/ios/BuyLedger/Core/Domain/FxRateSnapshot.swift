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

        return FxRateSnapshot(date: Date(timeIntervalSince1970: 0), base: .twd, rates: rates)
    }
}

// MARK: - Internal Method

extension FxRateSnapshot {

    /// 將快照中的匯率換算成一單位指定幣別對應的新台幣金額
    ///
    /// - Parameter currency: 要換算的幣別
    /// - Returns: 一單位指定幣別的新台幣匯率，無法換算時為 `nil`
    /// - Note: 只用於顯示與判斷匯率是否可用；換算金額用 ``twdAmount(for:in:)``
    func twdRate(for currency: CurrencyCode) -> Decimal? {
        if currency == .twd {
            return 1
        }

        if base == .twd, let rate = rates[currency], rate > 0 {
            return 1 / rate
        }

        if base == currency {
            return rates[.twd]
        }

        return nil
    }

    /// 將指定幣別的金額換算成新台幣
    ///
    /// - Parameters:
    ///   - amount: 要換算的金額
    ///   - currency: 金額的幣別
    /// - Returns: 新台幣金額，無法換算時為 `nil`
    /// - Note: 以新台幣為基準時直接除以匯率；``twdRate(for:)`` 的倒數是截斷值，乘上它會讓整數金額略小
    func twdAmount(for amount: Decimal, in currency: CurrencyCode) -> Decimal? {
        if currency == .twd {
            return amount
        }

        if base == .twd, let rate = rates[currency], rate > 0 {
            return amount / rate
        }

        if base == currency, let rate = rates[.twd] {
            return amount * rate
        }

        return nil
    }
}
