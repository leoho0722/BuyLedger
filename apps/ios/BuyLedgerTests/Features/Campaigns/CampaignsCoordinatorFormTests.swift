//
//  CampaignsCoordinatorFormTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `CampaignsCoordinator` 表單、確認框與通知的單元測試
@MainActor
struct CampaignsCoordinatorFormTests {

    /// 各畫面的 Store 工廠替身
    private let stores = MockAppStoreFactories()

    /// 驗證新增與編輯各開啟一個表單，表單開著時不開第二張
    ///
    /// - Parameter campaignID: 要編輯的開團；新增時為 `nil`
    @Test("新增與編輯各開啟一個表單", arguments: ["C1", nil])
    func showForm_表單已經開著_不開第二張(campaignID: Campaign.ID?) {
        // Given
        let coordinator = makeCoordinator()

        // When
        coordinator.showForm(for: campaignID)
        coordinator.showForm(for: "C9")

        // Then
        #expect(
            stores.campaignEditForm.requests == [
                CampaignEditFormStoreFactory.Request(
                    windowID: coordinator.windowID,
                    campaignID: campaignID
                ),
            ]
        )
        #expect(coordinator.sheet?.id == stores.campaignEditForm.stores.first?.handle.id)
        #expect(coordinator.isPresentingModal)
    }

    /// 驗證儲存與放棄都移除表單並關閉 Store 一次，之後可以再開啟
    ///
    /// - Parameter output: 表單要求關閉的輸出
    @Test(
        "儲存或放棄後移除表單，之後可以再開啟",
        arguments: [CampaignEditFormViewOutput.saved, .closeRequested]
    )
    func receive_表單儲存或放棄_移除後可以再開啟(output: CampaignEditFormViewOutput) throws {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showForm(for: nil)
        let handle = try #require(stores.campaignEditForm.stores.first).handle

        // When
        coordinator.receive(.form(output, from: handle.id))
        let isRemoved = coordinator.sheet == nil
        coordinator.sheetDidDismiss()
        coordinator.showForm(for: "C1")

        // Then
        #expect(isRemoved)
        #expect(stores.campaignEditForm.requests.map(\.campaignID) == [nil, "C1"])
        #expect(stores.campaignEditForm.closeCounts == [1, 0])
    }

    /// 驗證前一個表單晚到的關閉要求不影響目前的表單
    @Test("前一個表單晚到的關閉要求不影響目前的表單")
    func receive_前一個表單的關閉要求_目前的表單留著() throws {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showForm(for: nil)
        let previous = try #require(stores.campaignEditForm.stores.first).handle
        coordinator.receive(.form(.closeRequested, from: previous.id))
        coordinator.sheetDidDismiss()
        coordinator.showForm(for: "C1")

        // When
        coordinator.receive(.form(.closeRequested, from: previous.id))

        // Then
        #expect(coordinator.sheet?.id == stores.campaignEditForm.stores.last?.handle.id)
        #expect(stores.campaignEditForm.closeCounts == [1, 0])
    }

    /// 驗證往下滑關閉表單時請 Store 關閉，並在同一次操作內移除
    @Test("往下滑關閉表單時請 Store 關閉並移除")
    func dismissSheet_表單可以關閉_移除並關閉一次() throws {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showForm(for: "C1")
        let store = try #require(stores.campaignEditForm.stores.first)
        store.outputsOnIntent = [.closeRequested]

        // When
        coordinator.dismissSheet()

        // Then
        #expect(store.hasReceived([CampaignEditFormIntent.CloseRequested.shared]))
        #expect(coordinator.sheet == nil)
        #expect(store.closeCount == 1)
    }

    // spectra-scenario: campaign-write-ordering / A failure arriving while the form is open waits for it to close
    // spectra-scenario: campaign-write-ordering / A failure arriving while the form is open waits for it to close / automatic status update fails while the add form is open
    /// 驗證表單呈現與關閉動畫期間都不呈現確認框與通知，動畫結束後才出現
    @Test("確認框與通知等表單的關閉動畫結束才出現")
    func alertPlan_表單開著時有通知_動畫結束後才出現() throws {
        // Given
        stores.campaignList.initialViewState = .makeSample(notice: .calendarUnavailable)
        let coordinator = makeCoordinator()
        coordinator.showForm(for: nil)
        let handle = try #require(stores.campaignEditForm.stores.first).handle

        // When
        let planWhilePresented = coordinator.alertPlan
        coordinator.receive(.form(.saved, from: handle.id))
        let planWhileClosing = coordinator.alertPlan
        coordinator.sheetDidDismiss()

        // Then
        #expect(planWhilePresented == .empty)
        #expect(planWhileClosing == .empty)
        #expect(coordinator.alertPlan.listNotice == .calendarUnavailable)
        #expect(coordinator.isPresentingModal)
    }

    // spectra-scenario: campaign-calendar-reminder / The confirmation waits for the form and the dialogs
    /// 驗證提醒的成功提示等表單的關閉動畫結束才出現，而且不算佔用畫面
    @Test("提醒的成功提示等表單的關閉動畫結束才出現")
    func reminderFeedback_表單開著時提醒已改好_動畫結束後才出現() throws {
        // Given
        let feedback = CampaignReminderFeedback(sequence: 1, change: .added)
        stores.campaignList.initialViewState = .makeSample(reminderFeedback: feedback)
        let coordinator = makeCoordinator()
        coordinator.showForm(for: nil)
        let handle = try #require(stores.campaignEditForm.stores.first).handle

        // When
        let feedbackWhilePresented = coordinator.reminderFeedback
        coordinator.receive(.form(.saved, from: handle.id))
        let feedbackWhileClosing = coordinator.reminderFeedback
        coordinator.sheetDidDismiss()

        // Then
        #expect(feedbackWhilePresented == nil)
        #expect(feedbackWhileClosing == nil)
        #expect(coordinator.reminderFeedback == feedback)
        #expect(!coordinator.isPresentingModal)
    }

    /// 驗證有通知要使用者關閉時，提醒的成功提示先不顯示
    @Test("有通知時不顯示提醒的成功提示")
    func reminderFeedback_同時有通知_等通知關閉() {
        // Given
        stores.campaignList.initialViewState = .makeSample(
            notice: .autoCloseFailed,
            reminderFeedback: CampaignReminderFeedback(sequence: 1, change: .removed)
        )

        // When
        let coordinator = makeCoordinator()

        // Then
        #expect(coordinator.alertPlan.listNotice == .autoCloseFailed)
        #expect(coordinator.reminderFeedback == nil)
    }

    // spectra-scenario: campaign-calendar-reminder / A confirmation that is no longer true is withdrawn
    /// 驗證詳情寫入中先不顯示提醒的成功提示，可能正在刪除這個開團
    @Test("詳情寫入中不顯示提醒的成功提示")
    func reminderFeedback_詳情寫入中_先不顯示() {
        // Given
        stores.campaignList.initialViewState = .makeSample(
            reminderFeedback: CampaignReminderFeedback(sequence: 1, change: .added)
        )
        stores.campaignDetail.initialViewState = .makeSample(isWriting: true)
        let coordinator = makeCoordinator()
        let feedbackOnList = coordinator.reminderFeedback

        // When
        coordinator.showDetail(of: "C1")

        // Then
        #expect(feedbackOnList != nil)
        #expect(coordinator.reminderFeedback == nil)
    }

    /// 驗證離開畫面而沒收到關閉動畫結束時，回來之後補上
    @Test("沒收到關閉動畫結束時，回到畫面後補上")
    func screenAppeared_沒收到關閉動畫結束_不再佔用畫面() throws {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showForm(for: nil)
        let handle = try #require(stores.campaignEditForm.stores.first).handle
        coordinator.receive(.form(.closeRequested, from: handle.id))
        let wasOccupied = coordinator.isOccupiedBySheet

        // When
        coordinator.screenAppeared()

        // Then
        #expect(wasOccupied)
        #expect(!coordinator.isOccupiedBySheet)
    }

    /// 驗證表單的關閉動畫途中離開分頁時，不再佔用畫面，其他分頁才能顯示通知
    @Test("表單關閉動畫途中離開分頁時不再佔用畫面")
    func tabDeselected_表單關閉動畫途中_不再佔用畫面() throws {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showForm(for: nil)
        let handle = try #require(stores.campaignEditForm.stores.first).handle
        coordinator.receive(.form(.closeRequested, from: handle.id))
        let wasPresenting = coordinator.isPresentingModal

        // When
        coordinator.tabDeselected()

        // Then
        #expect(wasPresenting)
        #expect(!coordinator.isPresentingModal)
    }

    /// 驗證改名與刪除不需要導覽，訂單上的名稱已在同一次寫入內更新
    @Test("開團改名或刪除時不改變導覽")
    func receive_開團改名或刪除_不改變導覽() throws {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showDetail(of: "C1")
        let handle = try #require(stores.campaignDetail.stores.first).handle

        // When
        coordinator.receive(.list(.campaignDeleted(name: "三月日本團")))
        coordinator.receive(.detail(.campaignDeleted(name: "四月韓國團"), from: handle.id))
        coordinator.receive(
            .form(.campaignRenamed(previousName: "舊團", name: "新團"), from: handle.id)
        )

        // Then
        #expect(coordinator.selectedCampaignID == "C1")
        #expect(stores.campaignList.stores[0].intents.isEmpty)
    }
}

// MARK: - Nested Types

private extension CampaignsCoordinatorFormTests {

    /// 表單收到的意圖
    typealias CampaignEditFormIntent = SharedPresentation.campaigns.CampaignEditFormIntent
}

// MARK: - Private Method

private extension CampaignsCoordinatorFormTests {

    /// 建立已經有清單的 Coordinator
    ///
    /// - Returns: 受測的 Coordinator
    func makeCoordinator() -> CampaignsCoordinator {
        let coordinator = CampaignsCoordinator(
            factories: stores.factories.campaigns,
            navigate: { _ in }
        )
        coordinator.open()
        return coordinator
    }
}
