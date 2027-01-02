//
//  BLUITestSeedProfile.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/7/24.
//

#if DEBUG

import BuyLedgerSharedDebugSupport

/// UI 測試啟動時要寫入的種子資料組合
enum BLUITestSeedProfile: String, CaseIterable, Equatable, Sendable {

    /// 完全不寫入 (共 0 筆)，用於驗證各畫面的空狀態
    case empty

    /// 只寫主檔、不寫訂單 (共 21 筆)
    case lookupsOnly

    /// 主檔 + 訂單 3 筆 (共 24 筆)：當天、前一天、7 天前各 1 筆，狀態各異
    case minimalOrders

    /// 主檔與 8 筆訂單的測試資料，涵蓋多種狀態與幣別
    case fullOrders

    /// 一筆使用無卡付款方式並帶無卡折抵與補款的訂單，供清除無卡旗標後的回溯重算驗收
    case paymentMethodCorrection

    /// 2 筆來源訂單與 1 筆合併結果，供營收歸屬跨畫面一致性驗收
    case revenueAttribution

    /// 主檔 + 開團 2 筆 + 訂單 8 筆 (共 31 筆)
    case campaignsWithOrders

    /// 3 筆可合併的訂單，供合併流程測試
    case mergeCandidates

    /// 2 筆可合併的訂單，照片合計超過一筆訂單的上限，供挑選照片的步驟測試
    case mergePhotos

    /// 1 筆含 5 張照片的訂單，供照片上限測試
    case photos

    /// 5 筆訂單與 4 位客戶，供客戶排行測試
    case customerRanking

    /// 12 個月的訂單資料，供走勢圖與熱力圖測試
    case insightsRange

    /// 分類篩選的一般情境：2 個進行中開團、1 個已收單開團、10 筆訂單與 8 個商品類別
    case categoryFilter

    /// 分類篩選的大量情境：300 個商品類別 (5 個進行中) 與 30 種付款方式
    case categoryFilterLarge
}

// MARK: - Computed Properties

extension BLUITestSeedProfile {

    /// 直接寫進共用資料庫時使用的組合，內容和 SwiftData 的種子相同
    var sharedProfile: SharedDebugSupport.SeedProfile {
        switch self {
        case .empty:
            .EMPTY

        case .lookupsOnly:
            .LOOKUPS_ONLY

        case .minimalOrders:
            .MINIMAL_ORDERS

        case .fullOrders:
            .FULL_ORDERS

        case .paymentMethodCorrection:
            .PAYMENT_METHOD_CORRECTION

        case .revenueAttribution:
            .REVENUE_ATTRIBUTION

        case .campaignsWithOrders:
            .CAMPAIGNS_WITH_ORDERS

        case .mergeCandidates:
            .MERGE_CANDIDATES

        case .mergePhotos:
            .MERGE_PHOTOS

        case .photos:
            .PHOTOS

        case .customerRanking:
            .CUSTOMER_RANKING

        case .insightsRange:
            .INSIGHTS_RANGE

        case .categoryFilter:
            .CATEGORY_FILTER

        case .categoryFilterLarge:
            .CATEGORY_FILTER_LARGE
        }
    }
}

#endif
