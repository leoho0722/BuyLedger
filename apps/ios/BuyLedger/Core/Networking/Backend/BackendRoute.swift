//
//  BackendRoute.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// 後端提供的路由；路徑、方法與要用的 token 都由這裡決定
enum BackendRoute: Sendable {

    /// 以一個基準幣別表示的匯率
    /// - Parameter base: 作為基準的幣別
    case exchangeRates(base: CurrencyCode)

    /// 可用的幣別代碼
    case currencies

    /// AI 摘要可以選擇的供應商與模型
    case aiModels

    /// 取得 AI 摘要的憑證
    /// - Parameter body: 請求內容的 JSON
    case aiCredentials(body: Data)
}

// MARK: - Computed Properties

extension BackendRoute {

    /// 網址中主機之後的路徑
    var path: String {
        switch self {
        case .exchangeRates(let base):
            return "/v1/exchange-rates/\(base.rawValue)"

        case .currencies:
            return "/v1/currencies"

        case .aiModels:
            return "/v1/ai-models"

        case .aiCredentials:
            return "/v1/ai-credentials"
        }
    }

    /// HTTP 方法
    var method: HTTPMethod {
        switch self {
        case .exchangeRates, .currencies, .aiModels:
            return .get

        case .aiCredentials:
            return .post
        }
    }

    /// 請求內容；沒有內容時為 `nil`
    var body: Data? {
        switch self {
        case .exchangeRates, .currencies, .aiModels:
            return nil

        case .aiCredentials(let body):
            return body
        }
    }

    /// 第一次送出時使用的 token
    var firstToken: AppCheckTokenRequest {
        switch self {
        case .exchangeRates, .currencies, .aiModels:
            return .cached

        case .aiCredentials:
            // 看得到標頭的人可以拿 token 換取憑證，所以用有效時間較短的一種
            return .limitedUse
        }
    }

    /// 後端回 401 之後再送一次時使用的 token
    var renewedToken: AppCheckTokenRequest {
        switch self {
        case .exchangeRates, .currencies, .aiModels:
            return .renewed

        case .aiCredentials:
            return .limitedUse
        }
    }
}
