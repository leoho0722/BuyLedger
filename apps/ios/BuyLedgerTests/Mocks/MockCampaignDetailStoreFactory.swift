//
//  MockCampaignDetailStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 開團詳情 Store 工廠的替身，另外記下收到的要求，handle 停在載入中
@MainActor
final class MockCampaignDetailStoreFactory: MockStoreFactory<
    CampaignDetailViewState,
    any SharedPresentation.campaigns.CampaignDetailIntent,
    CampaignDetailViewOutput
> {

    // MARK: - Properties

    /// 依建立順序，經工廠要求開啟的詳情
    private(set) var requests: [CampaignDetailStoreFactory.Request] = []
}

// MARK: - Computed Properties

extension MockCampaignDetailStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: CampaignDetailStoreFactory {
        CampaignDetailStoreFactory(make: { request in
            MainActor.assumeIsolated {
                self.requests.append(request)
                return self.makeHandle(campaignID: request.campaignID)
            }
        })
    }
}

// MARK: - Internal Method

extension MockCampaignDetailStoreFactory {

    /// 建立一個停在載入中的 handle
    ///
    /// - Parameter campaignID: 詳情顯示的開團識別值
    /// - Returns: 新的 handle
    func makeHandle(campaignID: Campaign.ID) -> Handle {
        makeHandle(showing: .makeSample(campaignID: campaignID))
    }
}
