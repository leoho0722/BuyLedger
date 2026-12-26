//
//  CampaignAlertPlanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `CampaignAlertPlan` 的單元測試，涵蓋表單佔用畫面時的等待，以及確認框與通知的先後
@MainActor
struct CampaignAlertPlanTests {

    // spectra-scenario: campaign-write-ordering / A failure arriving while the form is open waits for it to close
    // spectra-scenario: campaign-write-ordering / A failure arriving while the form is open waits for it to close / automatic status update fails while the add form is open
    /// 驗證表單呈現中或正在關閉時，確認框與通知都等待
    @Test("表單佔用畫面時確認框與通知都等待")
    func init_表單佔用畫面_不呈現任何內容() {
        // Given
        let list = CampaignListViewState.makeSample(
            deletionCandidateName: "四月韓國團",
            notice: .autoCloseFailed
        )
        let detail = CampaignDetailViewState.makeSample(
            confirmation: .settlement(campaignName: "四月韓國團"),
            notice: .statusChangeFailed
        )

        // When
        let plan = CampaignAlertPlan(isOccupiedByForm: true, list: list, detail: detail)

        // Then
        #expect(plan == .empty)
    }

    /// 驗證有等待確認的操作時只呈現確認框，清單的確認先於詳情的確認，通知留到之後
    @Test("確認框先於通知，清單的確認先於詳情的確認")
    func init_同時有確認與通知_只呈現確認() {
        // Given
        let list = CampaignListViewState.makeSample(
            deletionCandidateName: "三月日本團",
            notice: .autoCloseFailed
        )
        let listWithoutConfirmation = CampaignListViewState.makeSample(notice: .autoCloseFailed)
        let detail = CampaignDetailViewState.makeSample(
            confirmation: .settlement(campaignName: "四月韓國團"),
            notice: .statusChangeFailed
        )

        // When
        let both = CampaignAlertPlan(isOccupiedByForm: false, list: list, detail: detail)
        let detailOnly = CampaignAlertPlan(
            isOccupiedByForm: false,
            list: listWithoutConfirmation,
            detail: detail
        )

        // Then
        #expect(
            both == CampaignAlertPlan(
                confirmation: .listDeletion(campaignName: "三月日本團"),
                detailNotice: nil,
                listNotice: nil
            )
        )
        #expect(
            detailOnly == CampaignAlertPlan(
                confirmation: .settlement(campaignName: "四月韓國團"),
                detailNotice: nil,
                listNotice: nil
            )
        )
    }

    /// 驗證清單與詳情都有通知時先呈現詳情的通知，詳情沒有通知或沒有開啟時呈現清單的通知
    @Test("詳情的通知先於清單的通知")
    func init_清單與詳情都有通知_先呈現詳情的通知() {
        // Given
        let list = CampaignListViewState.makeSample(notice: .calendarAccessDenied)
        let detail = CampaignDetailViewState.makeSample(notice: .statusChangeFailed)

        // When
        let both = CampaignAlertPlan(isOccupiedByForm: false, list: list, detail: detail)
        let afterDetail = CampaignAlertPlan(
            isOccupiedByForm: false,
            list: list,
            detail: .makeSample()
        )
        let withoutDetail = CampaignAlertPlan(isOccupiedByForm: false, list: list, detail: nil)

        // Then
        let listNotice = CampaignAlertPlan(
            confirmation: nil,
            detailNotice: nil,
            listNotice: .calendarAccessDenied
        )
        #expect(
            both == CampaignAlertPlan(
                confirmation: nil,
                detailNotice: .statusChangeFailed,
                listNotice: nil
            )
        )
        #expect(afterDetail == listNotice)
        #expect(withoutDetail == listNotice)
    }
}
