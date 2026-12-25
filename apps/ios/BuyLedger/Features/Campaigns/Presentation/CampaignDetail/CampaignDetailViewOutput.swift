//
//  CampaignDetailViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 開團詳情交給父層處理的輸出
enum CampaignDetailViewOutput: Equatable, Sendable {

    /// 前往另一個畫面
    ///
    /// - Parameter destination: 要前往的目的地
    case navigate(AppDestination)

    /// 開團已經不存在，要關閉詳情
    case closeRequested

    /// 開團已刪除，訂單上的名稱已一併移除
    ///
    /// - Parameter name: 已刪除的開團名稱
    case campaignDeleted(name: String)

    /// 有提醒的事要交給開團清單
    ///
    /// - Parameter request: 提醒要求
    case reminderRequested(CampaignReminderRequest)

    /// 使用者切換只看未收款，父層保存後建立下一個詳情時帶入
    ///
    /// - Parameter isShowingUnpaidOnly: 是否只顯示尚未全部收款的客戶
    case unpaidOnlyChanged(Bool)

    /// 要把一筆訂單改成另一個收款狀態，由訂單端寫入
    ///
    /// - Parameters:
    ///   - orderID: 訂單識別值
    ///   - status: 要改成的收款狀態
    case receiptStatusToggleRequested(orderID: LedgerOrder.ID, status: PaymentReceiptStatus)
}

// MARK: - Init

extension CampaignDetailViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    init(_ output: any SharedPresentation.campaigns.CampaignDetailOutput) {
        switch output.sealedType() {
        case .navigate(let navigate):
            self = .navigate(AppDestination(navigate.value.destination))

        case .closeRequested:
            self = .closeRequested

        case .campaignDeleted(let campaignDeleted):
            self = .campaignDeleted(name: campaignDeleted.value.name)

        case .reminderRequested(let reminderRequested):
            self = .reminderRequested(CampaignReminderRequest(reminderRequested.value.request))

        case .unpaidOnlyChanged(let unpaidOnlyChanged):
            self = .unpaidOnlyChanged(unpaidOnlyChanged.value.isShowingUnpaidOnly)

        case .receiptStatusToggleRequested(let toggle):
            self = .receiptStatusToggleRequested(
                orderID: toggle.value.orderId,
                status: PaymentReceiptStatus(toggle.value.status)
            )
        }
    }
}
