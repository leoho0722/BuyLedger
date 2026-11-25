//
//  BLUITestStubs.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/26.
//

#if DEBUG

import Foundation

/// UI 測試替身共用的固定資料
enum BLUITestStubs {

    // MARK: - Properties

    /// 僅供替身通過 API key 檢查，不會送出請求
    static let stubAPIKey = "ui-test-stub-key"

    /// 以 TWD 為基準的固定測試匯率 (非真實匯率，僅供畫面對照)
    static let twdBasedRates: [CurrencyCode: Decimal] = [
        .twd: 1,
        .krw: Decimal(sign: .plus, exponent: -2, significand: 4386),
        .jpy: Decimal(sign: .plus, exponent: -2, significand: 475),
        .usd: Decimal(sign: .plus, exponent: -4, significand: 308),
        .cny: Decimal(sign: .plus, exponent: -3, significand: 224),
        CurrencyCode(rawValue: "EUR"): Decimal(sign: .plus, exponent: -4, significand: 285),
    ]
}

#endif
