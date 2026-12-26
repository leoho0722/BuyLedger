//
//  CampaignEditFormViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 開團表單交給父層處理的輸出
enum CampaignEditFormViewOutput: Equatable, Sendable {

    /// 開團改了名稱，訂單上的名稱已一併更新
    ///
    /// - Parameters:
    ///   - previousName: 改名前的名稱
    ///   - name: 改名後的名稱
    case campaignRenamed(previousName: String, name: String)

    /// 儲存後要處理行事曆提醒，交給開團清單
    ///
    /// - Parameter request: 提醒要求
    case reminderRequested(CampaignReminderRequest)

    /// 開團已儲存，要關閉表單
    case saved

    /// 使用者放棄或沒有修改就離開，要關閉表單
    case closeRequested
}

// MARK: - Init

extension CampaignEditFormViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.campaigns.CampaignEditFormOutput) {
        switch output.sealedType() {
        case .campaignRenamed(let campaignRenamed):
            self = .campaignRenamed(
                previousName: campaignRenamed.value.previousName,
                name: campaignRenamed.value.name
            )

        case .reminderRequested(let reminderRequested):
            self = .reminderRequested(CampaignReminderRequest(reminderRequested.value.request))

        case .saved:
            self = .saved

        case .closeRequested:
            self = .closeRequested
        }
    }
}
