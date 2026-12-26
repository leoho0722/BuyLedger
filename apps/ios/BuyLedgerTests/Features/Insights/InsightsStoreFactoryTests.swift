//
//  InsightsStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `InsightsStoreFactory` 的單元測試，涵蓋建立的 handle 與 Preview 的固定資料
@MainActor
struct InsightsStoreFactoryTests {

    /// 驗證正式工廠建立的 handle 一開始是載入中，選取過去 12 個月
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("正式工廠建立的 handle 一開始是載入中")
    func make_共用資料庫_初始狀態是載入中() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let factory = InsightsStoreFactory(environment: environment)

            // When
            let handle = factory.make()

            // Then
            #expect(
                handle.host.viewState == InsightsViewState(
                    selectedRange: .twelveMonths,
                    content: .loading
                )
            )
            #expect(handle.close() == [])
        }
    }

    /// 驗證經宿主選擇期間後，畫面值立即是新的期間，不等統計算完
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("選擇期間後畫面值立即是新的期間")
    func send_選擇期間_畫面值立即更新() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = InsightsStoreFactory(environment: environment).make()

            // When
            handle.host.send(
                SharedPresentation.insights.InsightsIntent.RangeSelected(range: .SIX_MONTHS)
            )

            // Then
            #expect(handle.host.viewState.selectedRange == .sixMonths)
            #expect(handle.close() == [])
        }
    }

    /// 驗證經宿主送出畫面出現、點選開團與點選類別的意圖後，handle 依序各交出一次對映後的輸出
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("畫面出現、點開團與點類別後 handle 依序交出輸出")
    func send_出現與點選_交出對映後的輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = InsightsStoreFactory(environment: environment).make()
            var outputs: [InsightsViewOutput] = []

            // When
            handle.host.send(SharedPresentation.insights.InsightsIntent.ScreenAppeared.shared)
            handle.host.send(
                SharedPresentation.insights.InsightsIntent.CampaignTapped(name: "春季團")
            )
            handle.host.send(
                SharedPresentation.insights.InsightsIntent.CategoryTapped(name: "美妝")
            )
            handle.deliverOutputs {
                outputs.append($0)
            }

            // Then
            #expect(
                outputs == [
                    .refreshRequested,
                    .navigate(.campaignNamed(campaignName: "春季團")),
                    .navigate(.ordersOfCategory(categoryName: "美妝")),
                ]
            )
            #expect(handle.close() == [])
        }
    }

    /// 驗證 Preview 的 handle 顯示固定的分析內容，送出意圖不產生輸出
    @Test("Preview 的 handle 顯示固定內容而且沒有輸出")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = InsightsStoreFactory.previewValue.make()

        // When
        handle.host.send(SharedPresentation.insights.InsightsIntent.ScreenAppeared.shared)

        // Then
        #expect(handle.host.viewState == InsightsViewState.sample)
        #expect(handle.close() == [])
    }
}
