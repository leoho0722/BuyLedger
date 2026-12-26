//
//  CampaignViewOutputTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// 開團清單、詳情與表單輸出的單元測試，涵蓋共用模組每種輸出的對映
@MainActor
struct CampaignViewOutputTests {

    /// 驗證清單的導覽與刪除輸出各對映成同一種，並保留目的地與名稱
    @Test("清單的每種輸出各對映成一種")
    func init_清單的輸出_逐一對映() {
        // Given
        let outputs: [any SharedPresentation.campaigns.CampaignListOutput] = [
            SharedPresentation.campaigns.CampaignListOutput.Navigate(
                destination: SharedPresentation.Destination.CampaignDetail(campaignId: "C1")
            ),
            SharedPresentation.campaigns.CampaignListOutput.CampaignDeleted(name: "四月韓國團"),
        ]

        // When
        let mapped = outputs.map { CampaignListViewOutput($0) }

        // Then
        #expect(
            mapped == [
                .navigate(.campaignDetail(campaignID: "C1")),
                .campaignDeleted(name: "四月韓國團"),
            ]
        )
    }

    /// 驗證詳情的六種輸出各對映成同一種，並保留各自的內容
    @Test("詳情的每種輸出各對映成一種")
    func init_詳情的輸出_逐一對映() {
        // Given
        let outputs: [any SharedPresentation.campaigns.CampaignDetailOutput] = [
            SharedPresentation.campaigns.CampaignDetailOutput.Navigate(
                destination: SharedPresentation.Destination.CampaignForm(campaignId: "C1")
            ),
            SharedPresentation.campaigns.CampaignDetailOutput.CloseRequested.shared,
            SharedPresentation.campaigns.CampaignDetailOutput.CampaignDeleted(name: "四月韓國團"),
            SharedPresentation.campaigns.CampaignDetailOutput.ReminderRequested(
                request: SharedPresentation.campaigns.CampaignReminderRequest.RemovalFailed(
                    campaignId: "C1"
                )
            ),
            SharedPresentation.campaigns.CampaignDetailOutput.UnpaidOnlyChanged(
                isShowingUnpaidOnly: true
            ),
            SharedPresentation.campaigns.CampaignDetailOutput.ReceiptStatusToggleRequested(
                orderId: "O1",
                status: .RECEIVED
            ),
        ]

        // When
        let mapped = outputs.map { CampaignDetailViewOutput($0) }

        // Then
        #expect(
            mapped == [
                .navigate(.campaignForm(campaignID: "C1")),
                .closeRequested,
                .campaignDeleted(name: "四月韓國團"),
                .reminderRequested(.removalFailed(campaignID: "C1")),
                .unpaidOnlyChanged(true),
                .receiptStatusToggleRequested(orderID: "O1", status: .received),
            ]
        )
    }

    /// 驗證表單的四種輸出各對映成同一種，並保留各自的內容
    @Test("表單的每種輸出各對映成一種")
    func init_表單的輸出_逐一對映() {
        // Given
        let outputs: [any SharedPresentation.campaigns.CampaignEditFormOutput] = [
            SharedPresentation.campaigns.CampaignEditFormOutput.CampaignRenamed(
                previousName: "三月日本團",
                name: "四月韓國團"
            ),
            SharedPresentation.campaigns.CampaignEditFormOutput.ReminderRequested(
                request: SharedPresentation.campaigns.CampaignReminderRequest.Saved(
                    campaignId: "C1",
                    campaignName: "四月韓國團",
                    previousName: "三月日本團",
                    wantsReminder: false,
                    reminderEpochMillis: 1_777_712_400_000
                )
            ),
            SharedPresentation.campaigns.CampaignEditFormOutput.Saved.shared,
            SharedPresentation.campaigns.CampaignEditFormOutput.CloseRequested.shared,
        ]

        // When
        let mapped = outputs.map { CampaignEditFormViewOutput($0) }

        // Then
        #expect(
            mapped == [
                .campaignRenamed(previousName: "三月日本團", name: "四月韓國團"),
                .reminderRequested(
                    .saved(
                        campaignID: "C1",
                        campaignName: "四月韓國團",
                        previousName: "三月日本團",
                        wantsReminder: false,
                        reminderEpochMillis: 1_777_712_400_000
                    )
                ),
                .saved,
                .closeRequested,
            ]
        )
    }
}
