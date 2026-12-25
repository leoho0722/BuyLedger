//
//  CampaignListViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 開團清單交給父層處理的輸出
enum CampaignListViewOutput: Equatable, Sendable {

    /// 前往另一個畫面
    ///
    /// - Parameter destination: 要前往的目的地
    case navigate(AppDestination)

    /// 開團已刪除，訂單上的名稱已一併移除
    ///
    /// - Parameter name: 已刪除的開團名稱
    case campaignDeleted(name: String)
}

// MARK: - Init

extension CampaignListViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.campaigns.CampaignListOutput) {
        switch output.sealedType() {
        case .navigate(let navigate):
            self = .navigate(AppDestination(navigate.value.destination))

        case .campaignDeleted(let campaignDeleted):
            self = .campaignDeleted(name: campaignDeleted.value.name)
        }
    }
}
