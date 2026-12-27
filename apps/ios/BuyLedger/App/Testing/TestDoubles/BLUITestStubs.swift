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

    /// 後端替身發放的假憑證，不會送給 AI 供應商
    static let aiCredential = "ui-test-fake-credential"

    /// 後端替身回傳的模型選單
    static let aiModels = #"""
        {
          "providers": [
            {
              "id": "anthropic",
              "defaultModel": "claude-sonnet-5-6",
              "models": [
                { "id": "claude-haiku-5-5", "name": "Claude Haiku 5.5" },
                { "id": "claude-sonnet-5-6", "name": "Claude Sonnet 5.6" },
                { "id": "claude-opus-5-6", "name": "Claude Opus 5.6" }
              ]
            }
          ]
        }
        """#

    /// 自填的假金鑰，啟動時就存過或由測試輸入，不會送給 AI 供應商
    static let stubOwnAPIKey = "ui-test-own-key"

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
