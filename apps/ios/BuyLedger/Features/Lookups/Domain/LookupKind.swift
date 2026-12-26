//
//  LookupKind.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

/// 訂單引用的四種主檔種類
enum LookupKind: String, CaseIterable, Sendable {

    /// 訂單使用的來源主檔
    case orderSource

    /// 訂單使用的商品分類主檔
    case category

    /// 訂單使用的付款方式主檔
    case paymentMethod

    /// 訂單使用的對帳狀態主檔
    case reconciliationStatus
}
