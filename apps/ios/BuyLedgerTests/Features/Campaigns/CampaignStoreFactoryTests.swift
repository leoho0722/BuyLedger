//
//  CampaignStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignStoreFactory` 的單元測試，涵蓋正式工廠的讀取、導覽、刪除與提醒通知，以及 Preview 的固定資料
///
/// - Note: 狀態或輸出沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CampaignStoreFactoryTests {

    /// 驗證正式工廠建立的 handle 一開始是載入中，讀完空的資料庫後沒有開團
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("正式工廠建立的 handle 先載入中，讀完後沒有開團")
    func make_空的共用資料庫_讀完後沒有開團() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let factory = CampaignStoreFactory(environment: environment)

            // When
            let handle = factory.make()
            let initial = handle.host.viewState
            await handle.host.waitUntil { $0.content != .loading }

            // Then
            #expect(initial == .makeSample(content: .loading))
            #expect(handle.host.viewState == .makeSample(content: .empty))
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證新增、點選與編輯各交出一次對映後的目的地，不改變清單內容
    ///
    /// - Throws: 建立資料庫、寫入開團或關閉資料庫失敗時丟出錯誤
    @Test("新增、點選與編輯各交出一個目的地")
    func send_新增與點選與編輯_依序交出目的地() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedCampaignTestAccess(environment: environment).service
            try await service.saveCampaign(.fixture(id: "C1", name: "四月韓國團"))
            let handle = CampaignStoreFactory(environment: environment).make()
            await handle.host.waitUntil { $0.content != .loading }
            var outputs: [CampaignListViewOutput] = []

            // When
            handle.host.send(Intent.CreateTapped.shared)
            handle.host.send(Intent.CampaignSelected(campaignId: "C1"))
            handle.host.send(Intent.EditRequested(campaignId: "C1"))
            handle.deliverOutputs {
                outputs.append($0)
            }

            // Then
            #expect(
                outputs == [
                    .navigate(.campaignForm(campaignID: nil)),
                    .navigate(.campaignDetail(campaignID: "C1")),
                    .navigate(.campaignForm(campaignID: "C1")),
                ]
            )
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證確認刪除後開團從資料庫移除，並交出一次帶著名稱的刪除輸出
    ///
    /// - Throws: 建立資料庫、讀寫開團或關閉資料庫失敗時丟出錯誤
    @Test("確認刪除後移除開團並交出刪除輸出")
    func send_確認刪除_移除開團並交出名稱() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let service = SharedCampaignTestAccess(environment: environment).service
            try await service.saveCampaign(.fixture(id: "C1", name: "四月韓國團"))
            let handle = CampaignStoreFactory(environment: environment).make()
            await handle.host.waitUntil { $0.content != .loading }

            // When
            handle.host.send(Intent.DeleteRequested(campaignId: "C1"))
            let confirmation = handle.host.viewState.confirmation
            handle.host.send(Intent.DeleteConfirmed.shared)
            let outputs = await handle.host.waitForOutputs()
            await handle.host.waitUntil { $0.content == .empty }

            // Then
            let campaigns = try await service.fetchCampaigns()
            #expect(confirmation == .listDeletion(campaignName: "四月韓國團"))
            #expect(outputs == [.campaignDeleted(name: "四月韓國團")])
            #expect(handle.host.viewState.confirmation == nil)
            #expect(campaigns == [])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證詳情刪除開團後事件沒有移除的要求，由清單顯示通知，關閉後清除
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("事件沒有移除的要求由清單顯示通知")
    func send_事件沒有移除的要求_顯示通知後可以關閉() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = CampaignStoreFactory(environment: environment).make()
            let request = CampaignReminderRequest.removalFailed(campaignID: "C1")

            // When
            handle.host.send(Intent.ReminderRequested(request: request.sharedReminderRequest))
            let notice = handle.host.viewState.notice
            handle.host.send(Intent.NoticeDismissed.shared)

            // Then
            #expect(notice == .reminderRemovalAfterDeleteFailed)
            #expect(handle.host.viewState.notice == nil)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證 Preview 的 handle 顯示固定內容，送出意圖沒有輸出
    @Test("Preview 的 handle 顯示固定內容")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = CampaignStoreFactory.previewValue.make()

        // When
        handle.host.send(Intent.CreateTapped.shared)

        // Then
        #expect(handle.host.viewState == CampaignListViewState.sample)
        #expect(handle.close().isEmpty)
    }
}

// MARK: - Nested Types

private extension CampaignStoreFactoryTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.campaigns.CampaignListIntent
}
