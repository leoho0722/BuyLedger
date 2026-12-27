//
//  BLUITestLoadFailure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

#if DEBUG

/// UI 測試要模擬的載入失敗情境；訂單、開團與主檔的情境作用於共用 Store 的查詢
enum BLUITestLoadFailure: String, CaseIterable, Sendable {

    /// 不模擬失敗
    case none

    /// 訂單載入每次都失敗
    case orders

    /// 訂單只有第一次讀取先延遲再失敗，重試即成功；延遲讓啟動後才開啟的畫面也看得到這次失敗
    case ordersFirstReadOnly

    /// 訂單每次讀取都先延遲再失敗，用來驗證讀取中離開畫面
    case ordersDelayed

    /// 開團載入失敗
    case campaigns

    /// 主檔載入失敗
    case lookups

    /// 匯率每次讀取都先延遲再失敗，用來驗證讀取中切分頁
    case exchangeRatesDelayed

    /// 從未取得 AI 模型選單，每次讀取都失敗
    case aiModels

    /// 只有第一次取得 AI 模型選單失敗，重試即成功
    case aiModelsFirstReadOnly
}

#endif
