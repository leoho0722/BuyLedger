//
//  CampaignEditFormStoreBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

/// Swift 端經外觀類別使用開團表單共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct CampaignEditFormStoreBridgeTests {

    /// 驗證編輯既有開團時先讀取，讀好後帶入資料庫的內容與提醒時間
    ///
    /// - Throws: 建立資料庫、寫入開團或讀取串流失敗時丟出錯誤
    @Test("編輯既有開團時帶入資料庫的內容與提醒")
    func makeCampaignEditFormStore_編輯有提醒的開團_帶入內容與提醒() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let campaign = Campaign.fixture(
                id: "C1",
                name: "四月韓國團",
                closeDate: Date(timeIntervalSince1970: 1_776_211_200),
                status: .closed,
                notes: "第一行\n第二行"
            )
            let reminderTimestamp = Date(timeIntervalSince1970: 1_777_420_800)
            let access = SharedCampaignTestAccess(environment: environment)
            try await access.putCampaign(campaign)
            try await access.putReminderLink(
                CampaignReminderLink(
                    eventIdentifier: "EVENT",
                    reminderTimestamp: reminderTimestamp
                ),
                forCampaign: "C1"
            )

            // When
            let facade = environment.object.makeCampaignEditFormStore(
                windowId: "window",
                campaignId: "C1"
            )
            let initial = CampaignEditFormViewState(facade.currentState())
            let ready = try await firstViewState(of: facade) { $0.phase == .ready }
            facade.close()

            // Then
            #expect(!initial.isNewCampaign)
            #expect(initial.phase == .loading)
            #expect(!initial.canSave)
            #expect(
                ready.draft == CampaignDraft(
                    name: "四月韓國團",
                    openDate: campaign.openDate,
                    closeDate: Date(timeIntervalSince1970: 1_776_211_200),
                    status: .closed,
                    notes: "第一行\n第二行",
                    wantsReminder: true,
                    reminderTimestamp: reminderTimestamp
                )
            )
            #expect(ready.canSave)
        }
    }

    /// 驗證新增表單逐欄送出意圖後，狀態在送出當下就是新值，儲存後資料庫有同樣內容的開團
    ///
    /// - Throws: 建立資料庫、讀取開團或讀取串流失敗時丟出錯誤
    @Test("新增表單逐欄輸入後儲存，資料庫有同樣內容的開團")
    func send_逐欄輸入後儲存_寫入同樣內容() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeCampaignEditFormStore(
                windowId: "window",
                campaignId: nil
            )
            facade.send(intent: CampaignEditFormIntent.NameChanged(name: "五月日本團"))
            facade.send(
                intent: CampaignEditFormIntent.OpenDateChanged(epochMillis: 1_777_593_600_000)
            )
            facade.send(
                intent: CampaignEditFormIntent.CloseDateChanged(epochMillis: 1_778_803_200_000)
            )
            facade.send(
                intent: CampaignEditFormIntent.StatusSelected(
                    status: CampaignStatus.closed.sharedCampaignStatus
                )
            )
            facade.send(intent: CampaignEditFormIntent.NotesChanged(notes: "備註"))
            let edited = CampaignEditFormViewState(facade.currentState())

            // When
            facade.send(intent: CampaignEditFormIntent.SaveTapped.shared)
            for try await count in facade.outputSequence.asAsyncSequence() where count > 0 {
                break
            }
            let outputs = facade.takeOutputs().map { CampaignEditFormViewOutput($0) }
            facade.close()

            // Then
            let campaigns = try await SharedCampaignTestAccess(environment: environment)
                .fetchCampaigns()
            #expect(edited.isNewCampaign)
            #expect(edited.canSave)
            #expect(edited.draft.name == "五月日本團")
            #expect(outputs == [.saved])
            #expect(campaigns.map(\.name) == ["五月日本團"])
            #expect(campaigns.map(\.openDate) == [Date(timeIntervalSince1970: 1_777_593_600)])
            #expect(campaigns.map(\.closeDate) == [Date(timeIntervalSince1970: 1_778_803_200)])
            #expect(campaigns.map(\.status) == [.closed])
            #expect(campaigns.map(\.notes) == ["備註"])
        }
    }

    /// 驗證關閉後丟棄還沒取走的輸出，再送出意圖不改變輸入內容
    ///
    /// - Throws: 建立資料庫失敗時丟出錯誤
    @Test("關閉後沒有輸出而且送出意圖沒有作用")
    func close_有還沒取走的輸出_關閉後沒有輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeCampaignEditFormStore(
                windowId: "window",
                campaignId: nil
            )
            facade.send(intent: CampaignEditFormIntent.CloseRequested.shared)

            // When
            facade.close()
            facade.send(intent: CampaignEditFormIntent.NameChanged(name: "關閉後的名稱"))
            let outputs = facade.takeOutputs().map { CampaignEditFormViewOutput($0) }
            facade.close()

            // Then
            #expect(outputs == [])
            #expect(CampaignEditFormViewState(facade.currentState()).draft.name == "")
        }
    }
}

// MARK: - Nested Types

private extension CampaignEditFormStoreBridgeTests {

    /// 送給開團表單共用 Store 的意圖
    typealias CampaignEditFormIntent = SharedPresentation.campaigns.CampaignEditFormIntent
}

// MARK: - Private Method

private extension CampaignEditFormStoreBridgeTests {

    /// 等到狀態符合條件
    ///
    /// - Parameters:
    ///   - facade: 開團表單的共用 Store
    ///   - condition: 要等的條件
    /// - Returns: 第一個符合條件的畫面值；串流提前結束時是目前的畫面值
    /// - Throws: 讀取串流失敗時丟出錯誤
    func firstViewState(
        of facade: SharedPresentation.campaigns.CampaignEditFormStoreFacade,
        where condition: (_ viewState: CampaignEditFormViewState) -> Bool
    ) async throws -> CampaignEditFormViewState {
        for try await state in facade.state.asAsyncSequence() {
            let viewState = CampaignEditFormViewState(state)
            if condition(viewState) {
                return viewState
            }
        }
        return CampaignEditFormViewState(facade.currentState())
    }
}
