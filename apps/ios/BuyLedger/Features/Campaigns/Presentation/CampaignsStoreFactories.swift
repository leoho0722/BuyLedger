//
//  CampaignsStoreFactories.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared

/// 開團分頁各畫面建立共用 Store 的工廠，由 `CampaignsCoordinator` 取用
struct CampaignsStoreFactories: Sendable {

    // MARK: - Properties

    /// 開團清單
    var campaignList: CampaignListStoreFactory

    /// 開團詳情
    var campaignDetail: CampaignDetailStoreFactory

    /// 開團表單
    var campaignEditForm: CampaignEditFormStoreFactory
}

// MARK: - Init

/// 寫在 extension 才能保留合成的 memberwise init
extension CampaignsStoreFactories {

    /// 以共用物件建立正式使用的一組，每個畫面都使用同一個共用資料庫
    ///
    /// - Parameter environment: App 的共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(
            campaignList: CampaignListStoreFactory(environment: environment),
            campaignDetail: CampaignDetailStoreFactory(environment: environment),
            campaignEditForm: CampaignEditFormStoreFactory(environment: environment)
        )
    }
}

// MARK: - Computed Properties

#if DEBUG

extension CampaignsStoreFactories {

    /// Preview 使用的一組，每個畫面都是固定內容
    static var previewValue: Self {
        Self(
            campaignList: .previewValue,
            campaignDetail: .previewValue,
            campaignEditForm: .previewValue
        )
    }
}

#endif
