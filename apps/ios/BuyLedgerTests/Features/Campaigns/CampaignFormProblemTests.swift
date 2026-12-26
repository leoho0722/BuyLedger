//
//  CampaignFormProblemTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignFormProblem` 的單元測試，涵蓋共用原因的對映與說明文字
@MainActor
struct CampaignFormProblemTests {

    // spectra-scenario: campaign-write-ordering / Silent failure is not possible
    /// 驗證共用模組的四個原因各對映成一個原因，文字分別說明存檔失敗、別處修改、別處刪除與載入失敗
    @Test("四個原因逐一對映並各有說明文字")
    func init_共用模組的每個原因_對映並各有說明文字() {
        // Given
        let problems: [SharedPresentation.campaigns.CampaignFormProblem] = [
            .SAVE_FAILED,
            .CHANGED_ELSEWHERE,
            .REMOVED_ELSEWHERE,
            .RELOAD_FAILED,
        ]

        // When
        let mapped = problems.map { CampaignFormProblem($0) }

        // Then
        #expect(mapped == [.saveFailed, .changedElsewhere, .removedElsewhere, .reloadFailed])
        #expect(
            mapped.map { AppLanguage.traditionalChinese.resolve($0.message) } == [
                "開團儲存失敗，請稍後再試。",
                "內容已在別處修改。可以載入最新內容再編輯，或關閉表單。",
                "這項內容已在別處刪除，無法儲存。",
                "無法載入最新內容，請再試一次。",
            ]
        )
    }
}
