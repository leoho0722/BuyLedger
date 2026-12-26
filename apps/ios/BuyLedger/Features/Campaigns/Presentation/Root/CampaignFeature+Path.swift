//
//  CampaignFeature+Path.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import ComposableArchitecture

// MARK: - Nested Types

extension CampaignFeature {

    /// 開團導覽堆疊可推入的畫面
    @Reducer
    enum Path {

        /// 開團詳情
        ///
        /// - Parameter feature: 持有詳情共用 Store 的元素
        case detail(DetailElement)
    }
}

// MARK: - Equatable

extension CampaignFeature.Path.State: Equatable {}
