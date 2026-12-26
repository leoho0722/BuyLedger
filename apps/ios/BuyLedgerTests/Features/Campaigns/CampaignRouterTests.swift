//
//  CampaignRouterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `CampaignFeature` 的單元測試，涵蓋詳情與表單的開啟和關閉、提醒要求的轉送，以及交給根功能的委派
@MainActor
struct CampaignRouterTests {

    // MARK: - Properties

    /// 建立清單固定替身的工廠
    private let lists = MockCampaignStoreFactory()

    /// 建立詳情固定替身的工廠
    private let details = MockCampaignDetailStoreFactory()

    /// 建立表單固定替身的工廠
    private let forms = MockCampaignEditFormStoreFactory()

    /// 驗證清單與其他分頁使用同一個事件推入詳情，已開啟同一個開團時不建立第二個 Store
    @Test("清單與其他分頁推入同一個詳情時只建立一個")
    func navigationRequested_同一個開團_只推入一個詳情() async {
        // Given
        let store = makeStore(makeState())

        // When
        await store.send(
            .list(.delegate(.navigate(.campaignDetail(campaignID: "C1"))))
        )
        await store.receive(\.navigationRequested, .campaignDetail(campaignID: "C1")) {
            let handle = try #require(details.handles.first)
            $0.path[id: 0] = .detail(CampaignFeature.DetailElement.State(handle: handle))
        }
        await store.send(.navigationRequested(.campaignDetail(campaignID: "C1")))

        // Then
        await store.finish()
        #expect(
            details.requests == [
                CampaignDetailStoreFactory.Request(campaignID: "C1", isShowingUnpaidOnly: false),
            ]
        )
        #expect(store.state.path.count == 1)
    }

    /// 驗證已開啟詳情時前往另一個開團，只留下新的詳情，返回後回到清單
    @Test("前往另一個開團時取代目前的詳情")
    func navigationRequested_另一個開團_取代目前的詳情() async {
        // Given
        let store = makeStore(makeState(detailCampaignID: "C1"))

        // When
        await store.send(.navigationRequested(.campaignDetail(campaignID: "C2"))) {
            let handle = try #require(details.handles.last)
            $0.path.removeAll()
            $0.path[id: 1] = .detail(CampaignFeature.DetailElement.State(handle: handle))
        }
        let opened = store.state.detailCampaignID
        await store.send(.view(.detailClosed)) {
            $0.path.removeAll()
        }

        // Then
        await store.finish()
        #expect(opened == "C2")
        #expect(store.state.detailCampaignID == nil)
    }

    /// 驗證沒有清單的 Store 時共用資料庫還不能使用，不建立詳情也不呈現表單
    @Test("沒有清單時不建立詳情與表單")
    func navigationRequested_沒有清單_不建立詳情與表單() async {
        // Given
        let store = makeStore(CampaignFeature.State())

        // When
        await store.send(.navigationRequested(.campaignDetail(campaignID: "C1")))
        await store.send(.navigationRequested(.campaignForm(campaignID: nil)))

        // Then
        await store.finish()
        #expect(details.requests.isEmpty)
        #expect(forms.campaignIDs.isEmpty)
    }

    // spectra-scenario: campaign-management / Unpaid-only filter persists across leaving and re-entering detail
    /// 驗證詳情切換只看未收款後，之後建立的詳情沿用這個設定
    @Test("只看未收款在下一個詳情沿用")
    func unpaidOnlyChanged_之後開啟詳情_沿用設定() async {
        // Given
        let store = makeStore(makeState(detailCampaignID: "C1"))

        // When
        await store.send(
            .path(.element(id: 0, action: .detail(.delegate(.unpaidOnlyChanged(true)))))
        )
        await store.receive(\.unpaidOnlyChanged, true) {
            $0.isShowingUnpaidOnly = true
        }
        await store.send(.view(.detailClosed)) {
            $0.path.removeAll()
        }
        await store.send(.navigationRequested(.campaignDetail(campaignID: "C1"))) {
            let handle = try #require(details.handles.last)
            $0.path[id: 1] = .detail(CampaignFeature.DetailElement.State(handle: handle))
        }

        // Then
        await store.finish()
        #expect(
            details.requests == [
                CampaignDetailStoreFactory.Request(campaignID: "C1", isShowingUnpaidOnly: true),
            ]
        )
    }

    /// 驗證開團在別的畫面或另一個工作流程被刪除時，詳情要求關閉，回到清單
    @Test("開團在別處刪除時關閉詳情")
    func path_開團在別處刪除_關閉詳情() async {
        // Given
        let store = makeStore(makeState(detailCampaignID: "C1"))

        // When
        await store.send(.path(.element(id: 0, action: .detail(.delegate(.closeRequested)))))

        // Then
        await store.receive(\.detailCloseRequested) {
            $0.path.removeAll()
        }
        await store.finish()
        #expect(store.state.detailCampaignID == nil)
    }

    /// 驗證補送的關閉要求帶著前一個詳情的識別值時，不會關掉目前的詳情
    @Test("前一個詳情補送的關閉要求不影響目前的詳情")
    func detailCloseRequested_前一個詳情的識別值_目前的詳情留著() async {
        // Given
        let previous = details.makeHandle(campaignID: "C0")
        let store = makeStore(makeState(detailCampaignID: "C1"))

        // When
        await store.send(.detailCloseRequested(ObjectIdentifier(previous)))

        // Then
        await store.finish()
        #expect(store.state.detailCampaignID == "C1")
    }

    /// 驗證清單的新增與詳情的編輯各自開啟表單並帶入識別值，表單已呈現時不再建立
    ///
    /// - Parameter campaignID: 要編輯的開團識別值；新增時為 `nil`
    /// - Throws: 狀態裡沒有詳情時丟出錯誤
    @Test("新增與編輯各開啟一個表單", arguments: ["C1", nil])
    func navigationRequested_前往表單_只開啟一個表單(campaignID: Campaign.ID?) async throws {
        // Given
        let state = makeState(detailCampaignID: "C1")
        // 兩個案例共用編號的來源，所以不寫死
        let elementID = try #require(state.path.ids.first)
        let store = makeStore(state)
        let destination = AppDestination.campaignForm(campaignID: campaignID)

        // When
        await store.send(
            .path(.element(id: elementID, action: .detail(.delegate(.navigate(destination)))))
        )
        await store.receive(\.navigationRequested, destination) {
            let handle = try #require(forms.handles.first)
            $0.presentation.form = CampaignPresentationFeature.FormElement.State(handle: handle)
        }
        await store.send(.list(.delegate(.navigate(.campaignForm(campaignID: nil)))))
        await store.receive(\.navigationRequested, .campaignForm(campaignID: nil))

        // Then
        await store.finish()
        #expect(forms.campaignIDs == [campaignID])
    }

    /// 驗證下滑關閉表單時移除表單，關閉動畫結束後才不再佔用畫面，已推入的詳情留著
    @Test("下滑關閉表單後，動畫結束才輪到確認框與通知")
    func formOutputReceived_要求關閉_動畫結束後不再佔用畫面() async {
        // Given
        let store = makeStore(makeState(detailCampaignID: "C1", hasForm: true))

        // When
        await store.send(.view(.formOutputReceived(.closeRequested)))
        await store.receive(\.presentation.formCloseRequested) {
            $0.presentation.form = nil
            $0.presentation.isFormClosing = true
        }
        await store.send(.view(.formSheetDismissed)) {
            $0.presentation.isFormClosing = false
        }

        // Then
        await store.finish()
        #expect(store.state.detailCampaignID == "C1")
    }

    /// 驗證表單已移除之後才到的畫面輸出不處理
    @Test("表單已移除時不處理它的輸出")
    func formOutputReceived_沒有表單_不處理() async {
        // Given
        let store = makeStore(makeState())

        // When
        await store.send(.view(.formOutputReceived(.saved)))

        // Then
        await store.finish()
        #expect(store.state.presentation.form == nil)
    }

    // spectra-scenario: shared-presentation-store / A parent request is handled once
    /// 驗證詳情蓋住清單、清單的畫面沒有取走輸出時，表單與詳情的提醒要求各送進清單的 Store 一次
    @Test("清單不在畫面上時，表單與詳情的提醒要求各送到一次")
    func reminderRequested_清單不在畫面上_各送到清單一次() async {
        // Given
        let saved = CampaignReminderRequest.saved(
            campaignID: "C1",
            campaignName: "四月韓國團",
            previousName: nil,
            wantsReminder: true,
            reminderEpochMillis: 1_777_420_800_000
        )
        let removalFailed = CampaignReminderRequest.removalFailed(campaignID: "C1")
        let store = makeStore(makeState(detailCampaignID: "C1", hasForm: true))

        // When
        await store.send(.presentation(.form(.delegate(.reminderRequested(saved)))))
        await store.receive(\.presentation.delegate.reminderRequested, saved)
        await store.receive(\.reminderRequested, saved)
        await store.finish()
        let requestsFromForm = lists.reminderRequests
        await store.send(
            .path(.element(id: 0, action: .detail(.delegate(.reminderRequested(removalFailed)))))
        )
        await store.receive(\.reminderRequested, removalFailed)

        // Then
        await store.finish()
        #expect(requestsFromForm == [saved])
        #expect(lists.reminderRequests == [saved, removalFailed])
    }

    /// 驗證清單與詳情的刪除、表單的改名與詳情的收款切換，都原樣委派給根功能
    @Test("刪除、改名與收款切換委派給根功能")
    func delegate_刪除與改名與收款切換_委派給根功能() async {
        // Given
        let store = makeStore(makeState(detailCampaignID: "C1", hasForm: true))
        let toggle = CampaignDetailViewOutput.receiptStatusToggleRequested(
            orderID: "O1",
            status: .received
        )

        // When
        await store.send(.list(.delegate(.campaignDeleted(name: "三月日本團"))))
        await store.receive(\.delegate.campaignDeleted, "三月日本團")
        await store.send(
            .path(
                .element(id: 0, action: .detail(.delegate(.campaignDeleted(name: "四月韓國團"))))
            )
        )
        await store.receive(\.delegate.campaignDeleted, "四月韓國團")
        await store.send(
            .presentation(
                .form(.delegate(.campaignRenamed(previousName: "五月泰國團", name: "五月曼谷團")))
            )
        )
        await store.receive(\.presentation.delegate.campaignRenamed)
        await store.receive(\.delegate.campaignRenamed)
        await store.send(.path(.element(id: 0, action: .detail(.delegate(toggle)))))

        // Then
        await store.receive(\.delegate.receiptStatusToggled)
        await store.finish()
    }

    /// 驗證開團分頁以外的目的地委派給根功能，不改變詳情與表單
    @Test("其他分頁的目的地委派給根功能")
    func navigationRequested_其他分頁的目的地_委派給根功能() async {
        // Given
        let store = makeStore(makeState())
        let destination = AppDestination.ordersOfCustomer(customerName: "王小明")

        // When
        await store.send(.navigationRequested(destination))

        // Then
        await store.receive(\.delegate.navigationRequested, destination)
        await store.finish()
        #expect(details.requests.isEmpty)
        #expect(forms.campaignIDs.isEmpty)
    }

    /// 驗證移除所有 Store 時清單、詳情與表單都不留，跨詳情的篩選保留
    @Test("移除所有 Store 後只留跨詳情的篩選")
    func removeStores_清單詳情與表單_都移除() {
        // Given
        var state = makeState(detailCampaignID: "C1", hasForm: true)
        state.isShowingUnpaidOnly = true

        // When
        state.removeStores()

        // Then
        var expected = CampaignFeature.State()
        expected.isShowingUnpaidOnly = true
        #expect(state == expected)
    }
}

// MARK: - Private Method

private extension CampaignRouterTests {

    /// 建立已有清單的路由狀態
    ///
    /// - Parameters:
    ///   - detailCampaignID: 要先推入詳情的開團識別值
    ///   - hasForm: 是否先呈現表單
    /// - Returns: 元素都停在替身固定內容的路由狀態
    func makeState(
        detailCampaignID: Campaign.ID? = nil,
        hasForm: Bool = false
    ) -> CampaignFeature.State {
        var state = CampaignFeature.State()
        state.list = CampaignFeature.ListElement.State(handle: lists.makeHandle())
        if let detailCampaignID {
            state.showDetail(details.makeHandle(campaignID: detailCampaignID))
        }
        if hasForm {
            state.presentation.presentForm(forms.makeHandle())
        }
        return state
    }

    /// 建立以替身建立詳情與表單的測試 `store`
    ///
    /// - Parameter initial: 一開始的路由狀態
    /// - Returns: 使用指定狀態的測試 `store`
    func makeStore(_ initial: CampaignFeature.State) -> TestStoreOf<CampaignFeature> {
        TestStore(initialState: initial) {
            CampaignFeature()
        } withDependencies: {
            $0.campaignDetailStoreFactory = details.factory
            $0.campaignEditFormStoreFactory = forms.factory
        }
    }
}
