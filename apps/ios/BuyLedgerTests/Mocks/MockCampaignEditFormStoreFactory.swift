//
//  MockCampaignEditFormStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 開團表單 Store 工廠的替身，另外記下要編輯的開團，handle 可以輸入
@MainActor
final class MockCampaignEditFormStoreFactory: MockStoreFactory<
    CampaignEditFormViewState,
    any SharedPresentation.campaigns.CampaignEditFormIntent,
    CampaignEditFormViewOutput
> {

    // MARK: - Properties

    /// 依建立順序，經工廠要求編輯的開團識別值；新增時為 `nil`
    private(set) var campaignIDs: [Campaign.ID?] = []
}

// MARK: - Computed Properties

extension MockCampaignEditFormStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: CampaignEditFormStoreFactory {
        CampaignEditFormStoreFactory(make: { campaignID in
            MainActor.assumeIsolated {
                self.campaignIDs.append(campaignID)
                return self.makeHandle()
            }
        })
    }
}

// MARK: - Internal Method

extension MockCampaignEditFormStoreFactory {

    /// 建立一個可以輸入的 handle
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> Handle {
        makeHandle(showing: .makeSample())
    }
}
