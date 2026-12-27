//
//  CampaignEditFormStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignEditFormStoreFactory` 的單元測試，涵蓋輸入時的焦點、捨棄確認、儲存後的輸出、別處修改後重新載入，以及 Preview 的固定資料
///
/// - Note: 狀態或輸出沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct CampaignEditFormStoreFactoryTests {

    /// 驗證連續輸入名稱時宿主立即是新值而且焦點不動，關閉時先詢問，確認捨棄後交出關閉的要求
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("輸入名稱時焦點不動，確認捨棄後交出關閉的要求")
    func send_輸入名稱後捨棄_先詢問再要求關閉() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = CampaignEditFormStoreFactory.live(environment: environment)
                .make(makeRequest())
            let initial = handle.host.viewState
            handle.host.focusedField = .name

            // When
            handle.host.send(Intent.NameChanged(name: "四月"))
            handle.host.send(Intent.NameChanged(name: "四月韓國團"))
            let typed = handle.host.viewState.draft.name
            let focusWhileTyping = handle.host.focusedField
            handle.host.send(Intent.CloseRequested.shared)
            let isAsking = handle.host.viewState.isDiscardConfirmationPresented
            let outputsWhileAsking = handle.host.takeOutputs()
            handle.host.send(Intent.DiscardConfirmed.shared)

            // Then
            #expect(initial.isNewCampaign)
            #expect(initial.phase == .ready)
            #expect(!initial.canSave)
            #expect(typed == "四月韓國團")
            #expect(focusWhileTyping == .name)
            #expect(isAsking)
            #expect(outputsWhileAsking == [])
            #expect(handle.host.takeOutputs() == [.closeRequested])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證沒有修改時直接交出關閉的要求，不詢問
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("沒有修改時直接要求關閉")
    func send_沒有修改就關閉_直接要求關閉() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = CampaignEditFormStoreFactory.live(environment: environment)
                .make(makeRequest())

            // When
            handle.host.send(Intent.CloseRequested.shared)

            // Then
            #expect(!handle.host.viewState.isDiscardConfirmationPresented)
            #expect(handle.host.takeOutputs() == [.closeRequested])
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: campaign-management / Create a campaign
    /// 驗證新增開團儲存時收起鍵盤並停用儲存，寫入後交出已儲存的輸出
    ///
    /// - Throws: 建立資料庫、讀取開團或關閉資料庫失敗時丟出錯誤
    @Test("新增開團儲存後交出已儲存的輸出")
    func send_儲存新的開團_寫入後交出已儲存() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = CampaignEditFormStoreFactory.live(environment: environment)
                .make(makeRequest())
            handle.host.send(Intent.NameChanged(name: "四月韓國團"))
            handle.host.focusedField = .name

            // When
            handle.host.send(Intent.SaveTapped.shared)
            let saving = handle.host.viewState
            let focusWhileSaving = handle.host.focusedField
            let outputs = await handle.host.waitForOutputs()

            // Then
            let campaigns = try await SharedCampaignTestAccess(environment: environment)
                .fetchCampaigns()
            #expect(saving.isSaving)
            #expect(!saving.canSave)
            #expect(focusWhileSaving == nil)
            #expect(outputs == [.saved])
            #expect(campaigns.map(\.name) == ["四月韓國團"])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證開團在編輯途中被別處修改時說明原因並停用儲存，載入最新內容後可以再儲存，交出改名並建立提醒
    ///
    /// - Throws: 建立資料庫、讀寫開團或關閉資料庫失敗時丟出錯誤
    @Test("別處修改後載入最新內容，再儲存時交出改名並建立提醒")
    func send_別處修改後重新載入_再儲存時交出改名並建立提醒() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let access = SharedCampaignTestAccess(environment: environment)
            try await access.putCampaign(.fixture(id: "C1", name: "三月日本團"))
            let handle = CampaignEditFormStoreFactory.live(environment: environment).make(
                makeRequest(campaignID: "C1")
            )
            let initialPhase = handle.host.viewState.phase
            await handle.host.waitUntil { $0.phase == .ready }
            try await access.putCampaign(.fixture(id: "C1", name: "三月日本團", notes: "別處的備註"))

            // When
            handle.host.send(Intent.NameChanged(name: "四月韓國團"))
            handle.host.send(Intent.SaveTapped.shared)
            await handle.host.waitUntil { $0.problem != nil }
            let conflicted = handle.host.viewState
            handle.host.send(Intent.LatestContentRequested.shared)
            await handle.host.waitUntil { $0.phase == .ready }
            let reloaded = handle.host.viewState
            handle.host.send(Intent.NameChanged(name: "四月韓國團"))
            handle.host.send(Intent.ReminderToggled(isEnabled: true))
            handle.host.send(Intent.ReminderTimeChanged(epochMillis: 1_777_420_800_000))
            handle.host.send(Intent.SaveTapped.shared)
            let outputs = await handle.host.waitForOutputs()
            let detail = CampaignDetailStoreFactory.live(environment: environment).make(
                CampaignDetailStoreFactory.Request(
                    windowID: "window",
                    campaignID: "C1",
                    isShowingUnpaidOnly: false
                )
            )
            await detail.host.waitUntil {
                reminderTimestamp(in: $0) == Date(timeIntervalSince1970: 1_777_420_800)
            }

            // Then
            let campaigns = try await access.fetchCampaigns()
            #expect(initialPhase == .loading)
            #expect(conflicted.problem == .changedElsewhere)
            #expect(conflicted.draft.name == "四月韓國團")
            #expect(!conflicted.canSave)
            #expect(conflicted.canLoadLatest)
            #expect(reloaded.problem == nil)
            #expect(reloaded.draft.name == "三月日本團")
            #expect(reloaded.draft.notes == "別處的備註")
            #expect(
                outputs == [
                    .campaignRenamed(previousName: "三月日本團", name: "四月韓國團"),
                    .saved,
                ]
            )
            #expect(campaigns.map(\.name) == ["四月韓國團"])
            #expect(campaigns.map(\.notes) == ["別處的備註"])
            #expect(handle.close().isEmpty)
            #expect(detail.close().isEmpty)
        }
    }

    // spectra-scenario: campaign-management / Duplicate name is rejected before any write
    /// 驗證名稱和既有開團重複時不寫入，表單說明重複，修改名稱後清除
    ///
    /// - Throws: 建立資料庫、讀寫開團或關閉資料庫失敗時丟出錯誤
    @Test("名稱重複時不寫入，修改名稱後清除說明")
    func send_名稱重複_不寫入並說明() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let access = SharedCampaignTestAccess(environment: environment)
            try await access.putCampaign(.fixture(id: "C1", name: "四月韓國團"))
            let handle = CampaignEditFormStoreFactory.live(environment: environment)
                .make(makeRequest())
            handle.host.send(Intent.NameChanged(name: "四月韓國團"))

            // When
            handle.host.send(Intent.SaveTapped.shared)
            await handle.host.waitUntil { !$0.isSaving }
            let rejected = handle.host.viewState
            handle.host.send(Intent.NameChanged(name: "五月韓國團"))

            // Then
            let campaigns = try await access.fetchCampaigns()
            #expect(rejected.isNameTaken)
            #expect(!handle.host.viewState.isNameTaken)
            #expect(campaigns.map(\.id) == ["C1"])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證 Preview 的 handle 顯示固定內容，送出意圖沒有輸出
    @Test("Preview 的 handle 顯示固定內容")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = CampaignEditFormStoreFactory.previewValue.make(makeRequest())

        // When
        handle.host.send(Intent.CloseRequested.shared)

        // Then
        #expect(handle.host.viewState == CampaignEditFormViewState.sample)
        #expect(handle.close().isEmpty)
    }
}

// MARK: - Nested Types

private extension CampaignEditFormStoreFactoryTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.campaigns.CampaignEditFormIntent
}

// MARK: - Private Method

private extension CampaignEditFormStoreFactoryTests {

    /// 建立表單的要求，視窗固定
    ///
    /// - Parameter campaignID: 要編輯的開團識別值；新增時為 `nil`
    /// - Returns: 建立 Store 時決定的內容
    func makeRequest(campaignID: Campaign.ID? = nil) -> CampaignEditFormStoreFactory.Request {
        CampaignEditFormStoreFactory.Request(windowID: "window", campaignID: campaignID)
    }

    /// 詳情顯示的提醒時間
    ///
    /// - Parameter viewState: 詳情的畫面值
    /// - Returns: 提醒的時間；還沒讀到開團或沒有提醒時為 `nil`
    func reminderTimestamp(in viewState: CampaignDetailViewState) -> Date? {
        guard case .loaded(let content) = viewState.content else {
            return nil
        }
        return content.reminderTimestamp
    }
}
