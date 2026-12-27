//
//  AppCheckTokenRequest.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

/// 要取得哪一種 App Check token
enum AppCheckTokenRequest: Sendable {

    /// 可以重複使用的 token，還沒過期時使用記憶體中的那一個
    case cached

    /// 可以重複使用的 token，要求 App Check 換新；剛好有另一次取得還沒完成時，SDK 交回那一次的結果
    case renewed

    /// 有效時間較短的 token，每次都是新的
    case limitedUse
}
