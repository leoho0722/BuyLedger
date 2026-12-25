//
//  MockCampaignStoreFactory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

@testable import BuyLedger

/// 開團清單 Store 工廠的替身，handle 停在載入中
@MainActor
final class MockCampaignStoreFactory: MockStoreFactory<
    CampaignListViewState,
    any SharedPresentation.campaigns.CampaignListIntent,
    CampaignListViewOutput
> {}

// MARK: - Computed Properties

extension MockCampaignStoreFactory {

    /// 以這個替身建立 handle 的工廠
    var factory: CampaignStoreFactory {
        CampaignStoreFactory(make: {
            MainActor.assumeIsolated {
                self.makeHandle()
            }
        })
    }

    /// 依收到順序的提醒要求
    var reminderRequests: [CampaignReminderRequest] {
        intents.compactMap { intent in
            guard case .reminderRequested(let reminder) = intent.sealedType() else {
                return nil
            }
            return CampaignReminderRequest(reminder.value.request)
        }
    }
}

// MARK: - Internal Method

extension MockCampaignStoreFactory {

    /// 建立一個停在載入中的 handle
    ///
    /// - Returns: 新的 handle
    func makeHandle() -> Handle {
        makeHandle(showing: .makeSample(content: .loading))
    }
}
