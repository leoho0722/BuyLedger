//
//  BLUITestLoadFailure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

#if DEBUG

/// UI 測試要模擬的載入失敗情境；訂單、開團與主檔的情境作用於共用 Store 的查詢
struct BLUITestLoadFailure: RawRepresentable, Equatable, Sendable {

    // MARK: - Properties

    /// 訂單載入每次都失敗
    static let orders = BLUITestLoadFailure(rawValue: "orders", target: .orders)

    /// 訂單只有第一次讀取先延遲再失敗，重試即成功；延遲讓啟動後才開啟的畫面也看得到這次失敗
    static let ordersFirstReadOnly = BLUITestLoadFailure(
        rawValue: "ordersFirstReadOnly",
        target: .orders,
        isFirstReadOnly: true,
        isDelayed: true
    )

    /// 訂單每次讀取都先延遲再失敗，用來驗證讀取中離開畫面
    static let ordersDelayed = BLUITestLoadFailure(
        rawValue: "ordersDelayed",
        target: .orders,
        isDelayed: true
    )

    /// 開團載入失敗
    static let campaigns = BLUITestLoadFailure(rawValue: "campaigns", target: .campaigns)

    /// 主檔載入失敗
    static let lookups = BLUITestLoadFailure(rawValue: "lookups", target: .lookups)

    /// 匯率每次讀取都先延遲再失敗，用來驗證讀取中切分頁
    static let exchangeRatesDelayed = BLUITestLoadFailure(
        rawValue: "exchangeRatesDelayed",
        target: .exchangeRates,
        isDelayed: true
    )

    /// 從未取得 AI 模型選單，每次讀取都失敗
    static let aiModels = BLUITestLoadFailure(rawValue: "aiModels", target: .aiModels)

    /// 只有第一次取得 AI 模型選單失敗，重試即成功
    static let aiModelsFirstReadOnly = BLUITestLoadFailure(
        rawValue: "aiModelsFirstReadOnly",
        target: .aiModels,
        isFirstReadOnly: true
    )

    /// 每一種情境，解析啟動參數時從這裡找出相同字串的一組
    static let all = [
        orders,
        ordersFirstReadOnly,
        ordersDelayed,
        campaigns,
        lookups,
        exchangeRatesDelayed,
        aiModels,
        aiModelsFirstReadOnly,
    ]

    /// 傳給 `-BLUITestLoadFailure` 的值
    let rawValue: String

    /// 讀取失敗的對象
    let target: Target

    /// 是否只有第一次讀取失敗
    var isFirstReadOnly = false

    /// 失敗前是否先等待 `-BLUITestReadDelaySeconds` 指定的秒數
    var isDelayed = false
}

// MARK: - Init

extension BLUITestLoadFailure {

    /// 依啟動參數的值找出情境
    ///
    /// - Parameter rawValue: `-BLUITestLoadFailure` 的值
    init?(rawValue: String) {
        guard let failure = Self.all.first(where: { $0.rawValue == rawValue }) else {
            return nil
        }
        self = failure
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
