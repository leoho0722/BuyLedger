//
//  CampaignIntegrationTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/2.
//

import ComposableArchitecture

@testable import BuyLedger

/// 提供開團與訂單整合測試共用的根狀態建構操作
enum CampaignIntegrationTestSupport {}

// MARK: - Internal Method

extension CampaignIntegrationTestSupport {

    /// 建立訂單頁的開團副本與來源一致的根狀態，讓測試只觀察這次操作造成的差異
    ///
    /// - Parameters:
    ///   - campaigns: 開團來源與訂單頁的副本
    ///   - orders: 訂單來源
    /// - Returns: 各頁資料一致且尚未載入的根狀態
    static func makeRootState(campaigns: [Campaign], orders: [LedgerOrder]) -> RootFeature.State {
        var state = RootFeature.State()
        state.campaignLoad.campaigns = campaigns
        state.campaignLoad.hasLoaded = true
        state.orders.$orders.withLock {
            $0 = orders
        }
        state.orders.$campaigns.withLock {
            $0 = campaigns
        }
        return state
    }
}
