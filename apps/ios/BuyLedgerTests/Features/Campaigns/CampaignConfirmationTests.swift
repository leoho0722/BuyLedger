//
//  CampaignConfirmationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignConfirmation` 的單元測試，涵蓋共用確認的對映與確認框的文字
struct CampaignConfirmationTests {

    /// 驗證詳情的結團確認說明無法復原，按鈕不標成破壞性操作
    @Test("結團確認帶入開團名稱，按鈕不是破壞性操作")
    func init_結團確認_帶入開團名稱() {
        // Given
        let shared = SharedPresentation.campaigns.CampaignDetailConfirmation(
            kind: .SETTLEMENT,
            campaignName: "四月韓國團"
        )

        // When
        let confirmation = CampaignConfirmation(shared)

        // Then
        #expect(confirmation == CampaignConfirmation(kind: .settlement, campaignName: "四月韓國團"))
        #expect(
            texts(of: confirmation) == [
                "結團結算",
                "結算「四月韓國團」後就無法再改回進行中。確定要結團嗎？",
                "結團",
            ]
        )
        #expect(!confirmation.isDestructive)
    }

    /// 驗證詳情與清單的刪除確認使用同一組文字，說明訂單會保留，按鈕標成破壞性操作
    @Test("詳情與清單的刪除確認文字相同，按鈕是破壞性操作")
    func init_刪除確認_詳情與清單文字相同() {
        // Given
        let shared = SharedPresentation.campaigns.CampaignDetailConfirmation(
            kind: .DELETION,
            campaignName: "四月韓國團"
        )

        // When
        let detail = CampaignConfirmation(shared)
        let list = CampaignConfirmation(kind: .listDeletion, campaignName: "四月韓國團")

        // Then
        #expect(detail == CampaignConfirmation(kind: .detailDeletion, campaignName: "四月韓國團"))
        #expect(texts(of: detail) == texts(of: list))
        #expect(
            texts(of: list) == [
                "刪除開團",
                "刪除「四月韓國團」後無法復原。歸屬此開團的訂單會保留，但會變回未歸團。",
                "刪除",
            ]
        )
        #expect(detail.isDestructive)
        #expect(list.isDestructive)
    }
}

// MARK: - Private Method

private extension CampaignConfirmationTests {

    /// 取得確認框的正體中文標題、內文與確認按鈕
    ///
    /// - Parameter confirmation: 要讀取的確認
    /// - Returns: 依標題、內文、確認按鈕排列的文字
    func texts(of confirmation: CampaignConfirmation) -> [String] {
        [confirmation.title, confirmation.message, confirmation.confirmTitle].map {
            AppLanguage.traditionalChinese.resolve($0)
        }
    }
}
