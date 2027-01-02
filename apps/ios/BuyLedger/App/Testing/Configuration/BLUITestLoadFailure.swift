//
//  BLUITestLoadFailure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

#if DEBUG

/// UI 測試要模擬的載入失敗情境；訂單、開團與主檔的情境作用於共用 Store 的查詢
struct BLUITestLoadFailure: Equatable, Sendable {

    // MARK: - Properties

    /// 讀取失敗的對象
    let target: Target

    /// 是否只有第一次讀取失敗，重試即成功
    var isFirstReadOnly = false

    /// 失敗前是否先等待 `-BLUITestReadDelaySeconds` 指定的秒數
    var isDelayed = false
}

// MARK: - Init

extension BLUITestLoadFailure {

    /// 依啟動參數的值建立情境，無法辨識時為 `nil`
    ///
    /// - Parameter argument: `-BLUITestLoadFailure` 的值
    init?(argument: String) {
        switch argument {
        case "orders":
            self.init(target: .orders)

        case "ordersFirstReadOnly":
            // 延遲讓啟動後才開啟的畫面也看得到這次失敗
            self.init(target: .orders, isFirstReadOnly: true, isDelayed: true)

        case "ordersDelayed":
            // 用來驗證讀取中離開畫面
            self.init(target: .orders, isDelayed: true)

        case "campaigns":
            self.init(target: .campaigns)

        case "lookups":
            self.init(target: .lookups)

        case "exchangeRatesDelayed":
            // 用來驗證讀取中切分頁
            self.init(target: .exchangeRates, isDelayed: true)

        case "aiModels":
            self.init(target: .aiModels)

        case "aiModelsFirstReadOnly":
            self.init(target: .aiModels, isFirstReadOnly: true)

        default:
            return nil
        }
    }
}

// MARK: - Nested Types

extension BLUITestLoadFailure {

    /// 讀取失敗的對象
    enum Target: Sendable {

        /// 訂單
        case orders

        /// 開團
        case campaigns

        /// 主檔
        case lookups

        /// 匯率
        case exchangeRates

        /// AI 模型選單
        case aiModels
    }
}

#endif
