//
//  CampaignListStoreBridgeTests.swift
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

/// Swift 端經外觀類別使用開團清單共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct CampaignListStoreBridgeTests {

    // MARK: - Properties

    /// 測試使用的數值讀取器
    private let reader = SharedFieldReader.failingOnUnreadable

    /// 早於測試固定時間的結單日，2023 年 11 月 3 日
    private let pastCloseDate = Date(timeIntervalSince1970: 1_699_000_000)

    /// 驗證第一次讀到三個結單日已過的收單中開團時，清單與資料庫都改為停止收單，沒有結單日的不變
    ///
    /// - Throws: 建立資料庫、讀寫開團或讀取串流失敗時丟出錯誤
    @Test("第一次讀取時把結單日已過的開團改為停止收單")
    func makeCampaignListStore_三個結單日已過的開團_都改為停止收單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let access = SharedCampaignTestAccess(environment: environment)
            for id in ["C1", "C2", "C3"] {
                try await access.putCampaign(
                    .fixture(id: id, name: "開團 \(id)", closeDate: pastCloseDate)
                )
            }
            try await access.putCampaign(.fixture(id: "OPEN", name: "持續收單"))

            // When
            let facade = environment.object.makeCampaignListStore(windowId: "window")
            let initialContent = makeViewState(facade.currentState()).content
            let closed = try await firstViewState(of: facade) {
                items(in: $0).filter { $0.status == .closed }.count == 3
            }
            facade.close()

            // Then
            let campaigns = try await access.fetchCampaigns()
            let closedIDs = campaigns.filter { $0.status == .closed }.map(\.id)
            #expect(initialContent == .loading)
            #expect(items(in: closed).filter { $0.status == .ongoing }.map(\.id) == ["OPEN"])
            #expect(Set(closedIDs) == ["C1", "C2", "C3"])
        }
    }

    // spectra-scenario: campaign-management / Setting an overdue campaign back to ongoing
    /// 驗證結單日已過的開團在詳情改回收單中之後，清單重新讀取也不會再停止收單
    ///
    /// - Throws: 建立資料庫、讀寫開團或讀取串流失敗時丟出錯誤
    /// - Note: 另外新增一個開團並等到清單列出它，確認改回之後的重新讀取已經完成
    @Test("手動改回收單中的開團在重新讀取後仍是收單中")
    func state_改回收單中後重新讀取_仍是收單中() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let access = SharedCampaignTestAccess(environment: environment)
            try await access.putCampaign(
                .fixture(id: "C1", name: "四月韓國團", closeDate: pastCloseDate, status: .closed)
            )
            let list = environment.object.makeCampaignListStore(windowId: "window")
            _ = try await firstViewState(of: list) { items(in: $0).count == 1 }
            let detail = environment.object.makeCampaignDetailStore(
                windowId: "window",
                campaignId: "C1",
                isShowingUnpaidOnly: false
            )
            for try await state in detail.state.asAsyncSequence() {
                let viewState = CampaignDetailViewState(state, campaignID: "C1", reader: reader)
                if viewState.content != .loading {
                    break
                }
            }

            // When
            detail.send(
                intent: SharedPresentation.campaigns.CampaignDetailIntent.StatusSelected(
                    status: CampaignStatus.ongoing.sharedCampaignStatus
                )
            )
            _ = try await firstViewState(of: list) {
                items(in: $0).map(\.status) == [.ongoing]
            }
            try await access.putCampaign(.fixture(id: "C2", name: "五月日本團"))
            let refreshed = try await firstViewState(of: list) { items(in: $0).count == 2 }
            detail.close()
            list.close()

            // Then
            let campaigns = try await access.fetchCampaigns()
            #expect(items(in: refreshed).map(\.status) == [.ongoing, .ongoing])
            #expect(campaigns.map(\.status) == [.ongoing, .ongoing])
        }
    }

    /// 驗證點新增後收到輸出通知，輸出只能取走一次，關閉後再送出意圖沒有作用
    ///
    /// - Throws: 建立資料庫或讀取串流失敗時丟出錯誤
    @Test("點新增後取得一次輸出，關閉後沒有輸出")
    func send_點新增後關閉_只取得一次輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeCampaignListStore(windowId: "window")
            var outputCount: Int64 = 0

            // When
            facade.send(intent: CampaignListIntent.CreateTapped.shared)
            for try await count in facade.outputSequence.asAsyncSequence() {
                if count > 0 {
                    outputCount = count
                    break
                }
            }
            let outputs = facade.takeOutputs().map { CampaignListViewOutput($0) }
            let remaining = facade.takeOutputs().map { CampaignListViewOutput($0) }
            facade.close()
            facade.send(intent: CampaignListIntent.CreateTapped.shared)
            let outputsAfterClose = facade.takeOutputs().map { CampaignListViewOutput($0) }

            // Then
            #expect(outputCount == 1)
            #expect(outputs == [.navigate(.campaignForm(campaignID: nil))])
            #expect(remaining == [])
            #expect(outputsAfterClose == [])
        }
    }
}

// MARK: - Nested Types

private extension CampaignListStoreBridgeTests {

    /// 送給開團清單共用 Store 的意圖
    typealias CampaignListIntent = SharedPresentation.campaigns.CampaignListIntent
}

// MARK: - Private Method

private extension CampaignListStoreBridgeTests {

    /// 把共用模組的狀態對映成畫面值
    ///
    /// - Parameter state: 共用模組的開團清單狀態
    /// - Returns: 畫面值
    func makeViewState(
        _ state: SharedPresentation.campaigns.CampaignListState
    ) -> CampaignListViewState {
        CampaignListViewState(state, reader: reader)
    }

    /// 等到狀態符合條件
    ///
    /// - Parameters:
    ///   - facade: 開團清單的共用 Store
    ///   - condition: 要等的條件
    /// - Returns: 第一個符合條件的畫面值；串流提前結束時是目前的畫面值
    /// - Throws: 讀取串流失敗時丟出錯誤
    func firstViewState(
        of facade: SharedPresentation.campaigns.CampaignListStoreFacade,
        where condition: (_ viewState: CampaignListViewState) -> Bool
    ) async throws -> CampaignListViewState {
        for try await state in facade.state.asAsyncSequence() {
            let viewState = makeViewState(state)
            if condition(viewState) {
                return viewState
            }
        }
        return makeViewState(facade.currentState())
    }

    /// 取得清單目前列出的開團
    ///
    /// - Parameter viewState: 清單的畫面值
    /// - Returns: 依顯示順序的開團；沒有清單時為空陣列
    func items(in viewState: CampaignListViewState) -> [CampaignListItem] {
        guard case .sections(let sections, _) = viewState.content else {
            return []
        }
        return sections.flatMap(\.subgroups).flatMap(\.campaigns)
    }
}
