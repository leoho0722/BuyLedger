//
//  CampaignDetailStoreBridgeTests.swift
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

/// Swift 端經外觀類別使用開團詳情共用 Store 的單元測試
///
/// - Note: 狀態沒有送出時串流不會結束，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct CampaignDetailStoreBridgeTests {

    // MARK: - Properties

    /// 測試使用的數值讀取器
    private let reader = SharedFieldReader.failingOnUnreadable

    /// 驗證讀到開團後顯示提醒時間，結算只計入歸屬這個開團的訂單
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("讀到開團後顯示提醒時間與歸屬訂單的結算")
    func makeCampaignDetailStore_有提醒與訂單_顯示提醒與結算() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let reminderTimestamp = Date(timeIntervalSince1970: 1_777_420_800)
            try await seed(environment)
            try await SharedCampaignTestAccess(environment: environment).putReminderLink(
                CampaignReminderLink(
                    eventIdentifier: "EVENT",
                    reminderTimestamp: reminderTimestamp
                ),
                forCampaign: "C1"
            )

            // When
            let facade = makeFacade(environment)
            let initialContent = makeViewState(facade.currentState()).content
            let content = try await loadedContent(of: facade) { $0.reminderTimestamp != nil }
            facade.close()

            // Then
            #expect(initialContent == .loading)
            #expect(content?.name == "四月韓國團")
            #expect(content?.reminderTimestamp == reminderTimestamp)
            #expect(content?.figures?.settlement.receivables == 1500)
            #expect(content?.figures?.settlement.receivedAmount == 500)
            #expect(content?.figures?.settlement.outstandingAmount == 1000)
            #expect(Set(content?.figures?.distribution.map(\.customerName) ?? []) == ["陳美惠", "林書宇"])
        }
    }

    /// 驗證別處把訂單改為已收款後，開著的詳情直接換成新的結算，不回到載入中
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("訂單改為已收款後詳情直接換成新的結算")
    func state_訂單改為已收款_直接換成新的結算() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await seed(environment)
            let facade = makeFacade(environment)
            _ = try await loadedContent(of: facade) { _ in true }
            var contents: [CampaignDetailViewState.Content] = []

            // When
            try await saveOrder(
                id: "PENDING",
                customerName: "陳美惠",
                amount: 1000,
                receiptStatus: .received,
                in: environment
            )
            for try await state in facade.state.asAsyncSequence() {
                let content = makeViewState(state).content
                contents.append(content)
                if case .loaded(let loaded) = content,
                   loaded.figures?.settlement.outstandingAmount == 0 {
                    break
                }
            }
            let latest = makeViewState(facade.currentState()).content
            facade.close()

            // Then
            #expect(!contents.contains(.loading))
            #expect(contents.last == latest)
        }
    }

    /// 驗證關閉後丟棄還沒取走的輸出，再送出意圖沒有作用，重複關閉也沒有問題
    ///
    /// - Throws: 建立資料庫、寫入資料或讀取串流失敗時丟出錯誤
    @Test("關閉後沒有輸出而且送出意圖沒有作用")
    func close_有還沒取走的輸出_關閉後沒有輸出() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await seed(environment)
            let facade = makeFacade(environment)
            _ = try await loadedContent(of: facade) { _ in true }
            facade.send(intent: CampaignDetailIntent.EditTapped.shared)

            // When
            facade.close()
            facade.send(intent: CampaignDetailIntent.DeleteTapped.shared)
            let outputs = facade.takeOutputs().map { CampaignDetailViewOutput($0) }
            facade.close()

            // Then
            #expect(outputs == [])
            #expect(makeViewState(facade.currentState()).confirmation == nil)
        }
    }
}

// MARK: - Nested Types

private extension CampaignDetailStoreBridgeTests {

    /// 送給開團詳情共用 Store 的意圖
    typealias CampaignDetailIntent = SharedPresentation.campaigns.CampaignDetailIntent
}

// MARK: - Private Method

private extension CampaignDetailStoreBridgeTests {

    /// 寫入開團 `C1`、兩筆歸屬它的訂單與一筆沒有歸團的訂單
    ///
    /// - Parameter environment: 共用物件
    /// - Throws: 寫入失敗時丟出錯誤
    func seed(_ environment: KotlinReference<SharedEnvironment>) async throws {
        try await SharedCampaignTestAccess(environment: environment).putCampaign(
            .fixture(id: "C1", name: "四月韓國團")
        )
        try await saveOrder(
            id: "PENDING",
            customerName: "陳美惠",
            amount: 1000,
            receiptStatus: .pending,
            in: environment
        )
        try await saveOrder(
            id: "RECEIVED",
            customerName: "林書宇",
            amount: 500,
            receiptStatus: .received,
            in: environment
        )
        try await saveOrder(
            id: "OTHER",
            customerName: "王小明",
            amount: 300,
            receiptStatus: .pending,
            campaignNames: [],
            in: environment
        )
    }

    /// 新增或覆寫一筆訂單
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - customerName: 客戶姓名
    ///   - amount: 收款金額
    ///   - receiptStatus: 收款狀態
    ///   - campaignNames: 歸屬的開團名稱
    ///   - environment: 共用物件
    /// - Throws: 寫入失敗時丟出錯誤
    func saveOrder(
        id: String,
        customerName: String,
        amount: Decimal,
        receiptStatus: PaymentReceiptStatus,
        campaignNames: [String] = ["四月韓國團"],
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        let access = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
        try await access.putOrder(
            .fixture(
                id: id,
                customer: LedgerCustomer(name: customerName, initials: "XX", tier: .regular),
                chargedAmount: amount,
                campaignNames: campaignNames,
                paymentReceiptStatus: receiptStatus
            )
        )
    }

    /// 建立開團 `C1` 的詳情，顯示全部客戶
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 開團詳情的共用 Store
    func makeFacade(
        _ environment: KotlinReference<SharedEnvironment>
    ) -> SharedPresentation.campaigns.CampaignDetailStoreFacade {
        environment.object.makeCampaignDetailStore(
            windowId: "window",
            campaignId: "C1",
            isShowingUnpaidOnly: false
        )
    }

    /// 把共用模組的狀態對映成畫面值
    ///
    /// - Parameter state: 共用模組的開團詳情狀態
    /// - Returns: 畫面值
    func makeViewState(
        _ state: SharedPresentation.campaigns.CampaignDetailState
    ) -> CampaignDetailViewState {
        CampaignDetailViewState(state, campaignID: "C1", reader: reader)
    }

    /// 等到讀到的內容符合條件
    ///
    /// - Parameters:
    ///   - facade: 開團詳情的共用 Store
    ///   - condition: 要等的條件
    /// - Returns: 第一個符合條件的內容；串流提前結束時為 `nil`
    /// - Throws: 讀取串流失敗時丟出錯誤
    func loadedContent(
        of facade: SharedPresentation.campaigns.CampaignDetailStoreFacade,
        where condition: (_ content: CampaignDetailContent) -> Bool
    ) async throws -> CampaignDetailContent? {
        for try await state in facade.state.asAsyncSequence() {
            if case .loaded(let content) = makeViewState(state).content, condition(content) {
                return content
            }
        }
        return nil
    }
}
