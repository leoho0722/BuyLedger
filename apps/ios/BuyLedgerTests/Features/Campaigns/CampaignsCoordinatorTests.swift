//
//  CampaignsCoordinatorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import SwiftUI
import Testing

@testable import BuyLedger

/// `CampaignsCoordinator` 開啟詳情與返回清單的單元測試
@MainActor
@Suite(.timeLimit(.hangLimit))
struct CampaignsCoordinatorTests {

    /// 各畫面的 Store 工廠替身
    private let stores = MockAppStoreFactories()

    /// 驗證清單與其他分頁前往同一個開團時，只有一個詳情
    @Test("前往已經開著的開團時保留原本的詳情")
    func showDetail_已經開著同一個_保留原本的詳情() {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showDetail(of: "C1")
        let path = coordinator.path

        // When
        coordinator.showDetail(of: "C1")

        // Then
        #expect(coordinator.path == path)
        #expect(coordinator.path.count == 1)
        #expect(stores.campaignDetail.closeCounts == [0])
    }

    /// 驗證前往另一個開團時取代目前的詳情並關閉它的 Store
    @Test("前往另一個開團時取代目前的詳情")
    func showDetail_另一個開團_取代目前的詳情() {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showDetail(of: "C1")

        // When
        coordinator.showDetail(of: "C2")

        // Then
        #expect(coordinator.selectedCampaignID == "C2")
        #expect(coordinator.path.count == 1)
        #expect(stores.campaignDetail.closeCounts == [1, 0])
    }

    /// 驗證資料不能使用時不建立詳情與表單
    @Test("資料不能使用時不建立詳情與表單")
    func showDetail_沒有清單_不建立詳情與表單() {
        // Given
        let coordinator = makeCoordinator()
        coordinator.close()

        // When
        coordinator.showDetail(of: "C1")
        coordinator.showForm(for: nil)

        // Then
        #expect(coordinator.path.isEmpty)
        #expect(coordinator.sheet == nil)
        #expect(stores.campaignDetail.requests.isEmpty)
        #expect(stores.campaignEditForm.requests.isEmpty)
    }

    /// 驗證清單、詳情與表單都帶入所在視窗的識別值，另一個視窗的識別值不同
    @Test("清單、詳情與表單帶入同一個視窗的識別值")
    func open_兩個視窗_各自帶入所在視窗的識別值() {
        // Given
        let coordinator = makeCoordinator()
        let otherCoordinator = makeCoordinator()

        // When
        coordinator.showDetail(of: "C1")
        coordinator.showForm(for: nil)

        // Then
        #expect(coordinator.windowID != otherCoordinator.windowID)
        #expect(
            stores.campaignList.requests == [coordinator.windowID, otherCoordinator.windowID]
        )
        #expect(stores.campaignDetail.requests.map(\.windowID) == [coordinator.windowID])
        #expect(stores.campaignEditForm.requests.map(\.windowID) == [coordinator.windowID])
    }

    // spectra-scenario: campaign-management / Unpaid-only filter persists across leaving and re-entering detail
    /// 驗證「只看未收款」在返回清單、換另一個開團與重新建立 Store 之後都沿用
    @Test("只看未收款在之後開啟的詳情沿用")
    func receive_切換只看未收款_之後開啟的詳情沿用() throws {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showDetail(of: "C1")
        let store = try #require(stores.campaignDetail.stores.first)
        store.outputsOnIntent = [.unpaidOnlyChanged(true)]
        coordinator.sendToDetail(CampaignDetailIntent.UnpaidOnlyToggled(isOn: true))

        // When
        coordinator.selectCampaign(nil)
        coordinator.showDetail(of: "C2")
        coordinator.close()
        coordinator.open()
        coordinator.showDetail(of: "C1")

        // Then
        let requests = stores.campaignDetail.requests
        #expect(requests.map(\.campaignID) == ["C1", "C2", "C1"])
        #expect(requests.map(\.isShowingUnpaidOnly) == [false, true, true])
    }

    /// 驗證在清單選取開團時送給清單的 Store，由它的輸出決定前往哪裡
    @Test("選取開團時由清單的 Store 決定前往哪裡")
    func selectCampaign_選取開團_由清單的輸出決定() {
        // Given
        let destinations = DestinationLog()
        let coordinator = makeCoordinator(navigate: { destinations.append($0) })
        stores.campaignList.stores[0].outputsOnIntent = [
            .navigate(.campaignDetail(campaignID: "C1")),
        ]

        // When
        coordinator.selectCampaign("C1")

        // Then
        #expect(
            stores.campaignList.stores[0].hasReceived(
                [CampaignListIntent.CampaignSelected(campaignId: "C1")]
            )
        )
        #expect(destinations.values == [.campaignDetail(campaignID: "C1")])
    }

    /// 驗證清單的綁定寫入選取之後立刻讀得到新的值，寫入 `nil` 時回到清單；讀到舊的值時清單會取消選取
    @Test("清單的綁定寫入選取之後立刻讀得到新的值")
    func listSelection_寫入選取_立刻讀到新的值() {
        // Given
        let opened = LockedValue<CampaignsCoordinator?>(nil)
        let coordinator = makeCoordinator { destination in
            if case .campaignDetail(let campaignID) = destination {
                opened.value?.showDetail(of: campaignID)
            }
        }
        opened.setValue(coordinator)
        stores.campaignList.stores[0].outputsOnIntent = [
            .navigate(.campaignDetail(campaignID: "C1")),
        ]
        let selection = coordinator.listSelection.binding

        // When
        let initial = selection.wrappedValue
        selection.wrappedValue = "C1"
        let selected = selection.wrappedValue
        selection.wrappedValue = nil

        // Then
        #expect(initial == nil)
        #expect(selected == "C1")
        #expect(selection.wrappedValue == nil)
        #expect(coordinator.path.isEmpty)
    }

    /// 驗證系統返回清單時關閉詳情一次，還沒取走的輸出仍處理一次
    @Test("返回清單時關閉詳情一次，等待中的輸出仍處理")
    func selectCampaign_返回清單_關閉詳情並處理等待中的輸出() throws {
        // Given
        let destinations = DestinationLog()
        let coordinator = makeCoordinator(navigate: { destinations.append($0) })
        coordinator.showDetail(of: "C1")
        let store = try #require(stores.campaignDetail.stores.first)
        store.emit(.navigate(.orderDetail(orderID: "A1")))

        // When
        coordinator.selectCampaign(nil)

        // Then
        #expect(coordinator.path.isEmpty)
        #expect(store.closeCount == 1)
        #expect(destinations.values == [.orderDetail(orderID: "A1")])
    }

    /// 驗證開團在別處刪除時關閉它的詳情，前一個詳情晚到的要求不影響目前的詳情
    @Test("詳情要求關閉時只關閉送出要求的那一個")
    func receive_詳情要求關閉_只關閉送出的那一個() throws {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showDetail(of: "C1")
        let previous = try #require(stores.campaignDetail.stores.first).handle
        coordinator.showDetail(of: "C2")
        let current = try #require(stores.campaignDetail.stores.last).handle

        // When
        coordinator.receive(.detail(.closeRequested, from: previous.id))
        let selectedCampaignID = coordinator.selectedCampaignID
        coordinator.receive(.detail(.closeRequested, from: current.id))

        // Then
        #expect(selectedCampaignID == "C2")
        #expect(coordinator.path.isEmpty)
        #expect(stores.campaignDetail.closeCounts == [1, 1])
    }

    /// 驗證資料不能使用時關閉清單、詳情與表單各一次
    @Test("資料不能使用時關閉所有 Store")
    func close_有詳情與表單_全部關閉() {
        // Given
        let coordinator = makeCoordinator()
        coordinator.showDetail(of: "C1")
        coordinator.showForm(for: "C1")

        // When
        coordinator.close()

        // Then
        #expect(coordinator.list == nil)
        #expect(coordinator.path.isEmpty)
        #expect(coordinator.sheet == nil)
        #expect(!coordinator.isPresentingModal)
        #expect(stores.campaignList.closeCounts == [1])
        #expect(stores.campaignDetail.closeCounts == [1])
        #expect(stores.campaignEditForm.closeCounts == [1])
    }

    /// 驗證已經有清單時不重新建立
    @Test("已經有清單時不重新建立")
    func open_已經有清單_不重新建立() {
        // Given
        let coordinator = makeCoordinator()

        // When
        coordinator.open()

        // Then
        #expect(stores.campaignList.closeCounts == [0])
    }
}

// MARK: - Nested Types

private extension CampaignsCoordinatorTests {

    /// 清單收到的意圖
    typealias CampaignListIntent = SharedPresentation.campaigns.CampaignListIntent

    /// 詳情收到的意圖
    typealias CampaignDetailIntent = SharedPresentation.campaigns.CampaignDetailIntent
}

// MARK: - Private Method

private extension CampaignsCoordinatorTests {

    /// 建立已經有清單的 Coordinator
    ///
    /// - Parameter navigate: 前往其他畫面，預設不處理
    /// - Returns: 受測的 Coordinator
    func makeCoordinator(
        navigate: @escaping @MainActor (AppDestination) -> Void = { _ in }
    ) -> CampaignsCoordinator {
        let coordinator = CampaignsCoordinator(
            factories: stores.factories.campaigns,
            navigate: navigate
        )
        coordinator.open()
        return coordinator
    }
}
