//
//  CampaignDetailViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `CampaignDetailViewState` 的單元測試，涵蓋詳情內容、結算、分貨、確認與通知的對映
@MainActor
struct CampaignDetailViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的數值紀錄
    private let faults = EventLog()

    /// 對映使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "開團詳情", record: { faults.append($0) })
    }

    /// 驗證載入中與失敗各是一種內容，識別值、只看未收款、寫入中與通知一併保留
    @Test("載入中與失敗各是一種內容，其餘欄位一併對映")
    func init_還沒有內容_分辨載入中與失敗() {
        // Given
        let loading = makeState(content: Shared.CampaignDetailContent.Loading.shared)
        let failed = Shared.CampaignDetailState(
            content: Shared.CampaignDetailContent.Failed.shared,
            isShowingUnpaidOnly: true,
            confirmation: Shared.CampaignDetailConfirmation(
                kind: .DELETION,
                campaignName: "四月韓國團"
            ),
            isWriting: true,
            notice: .SETTLEMENT_FAILED
        )

        // When
        let loadingViewState = makeViewState(loading)
        let failedViewState = makeViewState(failed)

        // Then
        #expect(loadingViewState == .makeSample(campaignID: "C1"))
        #expect(!loadingViewState.isPresentingModal)
        #expect(
            failedViewState == .makeSample(
                campaignID: "C1",
                content: .failed,
                isShowingUnpaidOnly: true,
                confirmation: .detailDeletion(campaignName: "四月韓國團"),
                isWriting: true,
                notice: .settlementFailed
            )
        )
        #expect(failedViewState.isPresentingModal)
    }

    // spectra-scenario: campaign-management / Settlement totals
    // spectra-scenario: campaign-management / Group by customer
    /// 驗證開團資訊、結算與分貨的每個欄位都對映，沒有設定的日期沒有值
    @Test("開團資訊、結算與分貨的每個欄位都對映")
    func init_讀到開團_每個欄位逐一對映() {
        // Given
        let state = makeState(content: makeLoaded())

        // When
        let viewState = makeViewState(state)

        // Then
        #expect(viewState.content == .loaded(expectedContent))
        #expect(faults.events == [])
    }

    /// 驗證讀不懂的金額與毛利率沒有值而不是 0，每個欄位各記一次紀錄
    @Test("讀不懂的數值沒有值並記下欄位名稱")
    func init_讀不懂的數值_沒有值並記下欄位名稱() {
        // Given
        let settlement = Shared.CampaignSettlement(
            receivables: "1,000",
            receivedAmount: "",
            outstandingAmount: "x",
            receivedRatio: 0,
            totalCost: "NaN",
            profit: "1 000",
            margin: "20%",
            arrivedCount: 0,
            activeCount: 0,
            deliveryRatio: 0
        )
        let item = makeItem(totalAmount: "x", chargedAmount: "x")

        // When
        let mapped = CampaignSettlement(settlement, reader: reader)
        let mappedItem = CampaignDistributionItem(item, reader: reader)

        // Then
        #expect(
            [
                mapped.receivables,
                mapped.receivedAmount,
                mapped.outstandingAmount,
                mapped.totalCost,
                mapped.profit,
                mapped.margin,
                mappedItem.totalAmount,
                mappedItem.orders.first?.chargedAmount,
            ].allSatisfy { $0 == nil }
        )
        #expect(
            Set(faults.events) == [
                "開團詳情的欄位讀不懂：settlement.receivables",
                "開團詳情的欄位讀不懂：settlement.receivedAmount",
                "開團詳情的欄位讀不懂：settlement.outstandingAmount",
                "開團詳情的欄位讀不懂：settlement.totalCost",
                "開團詳情的欄位讀不懂：settlement.profit",
                "開團詳情的欄位讀不懂：settlement.margin",
                "開團詳情的欄位讀不懂：distribution.totalAmount",
                "開團詳情的欄位讀不懂：distribution.orders.chargedAmount",
            ]
        )
        #expect(faults.events.count == 8)
    }

    /// 驗證讀不到訂單時仍顯示開團資訊，結算與分貨沒有值
    @Test("讀不到訂單時顯示開團資訊但沒有結算與分貨")
    func init_讀不到訂單_保留開團資訊且沒有結算與分貨() {
        // Given
        let state = makeState(
            content: makeLoaded(isOrderReadFailed: true, hasFigures: false)
        )

        // When
        let viewState = makeViewState(state)

        // Then
        guard case .loaded(let content) = viewState.content else {
            Issue.record("應該顯示開團詳情")
            return
        }
        #expect(content.name == "四月韓國團")
        #expect(content.notes == "集運倉收滿即出。")
        #expect(content.figures == nil)
        #expect(content.isOrderReadFailed)
        #expect(faults.events == [])
    }

    /// 驗證讀到過訂單之後又讀取失敗時，保留結算與分貨，並標示讀取失敗
    @Test("讀到過訂單之後讀取失敗時保留結算與分貨")
    func init_讀到過之後訂單讀取失敗_保留結算與分貨() {
        // Given
        let state = makeState(content: makeLoaded(isOrderReadFailed: true))

        // When
        let viewState = makeViewState(state)

        // Then
        guard case .loaded(let content) = viewState.content else {
            Issue.record("應該顯示開團詳情")
            return
        }
        #expect(content.isOrderReadFailed)
        #expect(content.figures?.settlement.receivables == 16_780)
        #expect(content.figures?.distribution.count == 1)
    }

    /// 驗證分貨區沒有客戶時，只看未收款說明都已收款，否則說明沒有歸屬訂單
    ///
    /// - Parameters:
    ///   - isShowingUnpaidOnly: 是否只看未收款
    ///   - expected: 預期文字
    @Test(
        "分貨區的空狀態依只看未收款說明原因",
        arguments: zip([false, true], ["尚無歸屬此開團的訂單。", "全部已收款。"])
    )
    func distributionEmptyMessage_只看未收款_說明都已收款(
        isShowingUnpaidOnly: Bool,
        expected: String
    ) {
        // Given
        let viewState = CampaignDetailViewState.makeSample(
            isShowingUnpaidOnly: isShowingUnpaidOnly
        )

        // When
        let text = AppLanguage.traditionalChinese.resolve(viewState.distributionEmptyMessage)

        // Then
        #expect(text == expected)
    }

    // spectra-scenario: campaign-management / Settle a closed campaign
    /// 驗證結團選單項目在結團前顯示結團結算，結團後顯示已結團
    ///
    /// - Parameters:
    ///   - isSettled: 是否已結團
    ///   - expected: 預期文字
    @Test("結團選單項目依是否已結團顯示", arguments: zip([false, true], ["結團結算", "已結團"]))
    func settleActionTitle_是否已結團_顯示對應文字(isSettled: Bool, expected: String) {
        // Given
        let content = CampaignDetailContent(
            makeLoaded(isSettled: isSettled),
            reader: reader
        )

        // When
        let text = AppLanguage.traditionalChinese.resolve(content.settleActionTitle)

        // Then
        #expect(text == expected)
    }

    /// 驗證客戶全部收款時朗讀已收款，否則朗讀待收款，文字隨語言改變
    ///
    /// - Parameters:
    ///   - isFullyReceived: 是否全部已收款
    ///   - expected: 正體中文與英文的預期文字
    @Test(
        "收款狀態的朗讀文字隨語言改變",
        arguments: zip([true, false], [["已收款", "Received"], ["待收款", "Pending Payment"]])
    )
    func receiptAccessibilityLabel_是否全部收款_朗讀對應文字(
        isFullyReceived: Bool,
        expected: [String]
    ) {
        // Given
        let item = CampaignDistributionItem(
            makeItem(isFullyReceived: isFullyReceived),
            reader: reader
        )

        // When
        let texts = [AppLanguage.traditionalChinese, .english].map {
            $0.resolve(item.receiptAccessibilityLabel)
        }

        // Then
        #expect(texts == expected)
    }

    /// 驗證沒有商品的訂單和訂單清單使用同一段文字
    @Test("沒有商品的訂單顯示和訂單清單相同的文字")
    func displayItemSummary_沒有商品_使用訂單清單的文字() {
        // Given
        let withItems = makeOrder(itemSummary: "香水 x1")
        let withoutItems = makeOrder(itemSummary: nil)

        // When
        let texts = [withItems, withoutItems].map {
            CampaignOrderItem($0, reader: reader).displayItemSummary
        }

        // Then
        #expect(texts == ["香水 x1", LedgerOrder.emptyItemSummary])
    }
}

// MARK: - Nested Types

private extension CampaignDetailViewStateTests {

    /// 共用模組的開團型別所在的命名空間
    typealias Shared = SharedPresentation.campaigns
}

// MARK: - Computed Properties

private extension CampaignDetailViewStateTests {

    /// `makeLoaded(isSettled:)` 的預設內容對映後的值
    var expectedContent: CampaignDetailContent {
        CampaignDetailContent(
            name: "四月韓國團",
            status: .closed,
            isSettled: false,
            openDate: Date(timeIntervalSince1970: 1_775_779_200),
            closeDate: Date(timeIntervalSince1970: 1_777_507_200),
            settledDate: nil,
            notes: "集運倉收滿即出。",
            reminderTimestamp: Date(timeIntervalSince1970: 1_777_420_800),
            isOrderReadFailed: false,
            figures: CampaignDetailFigures(
                settlement: CampaignSettlement(
                    receivables: 16_780,
                    receivedAmount: 11_800,
                    outstandingAmount: 4_980,
                    receivedRatio: 0.7,
                    totalCost: .literal("13425.5"),
                    profit: .literal("3354.5"),
                    margin: .literal("0.2"),
                    arrivedCount: 1,
                    activeCount: 2,
                    deliveryRatio: 0.5
                ),
                distribution: [
                    CampaignDistributionItem(
                        customerName: "陳美惠",
                        totalQuantity: 3,
                        totalAmount: 4_980,
                        isFullyReceived: false,
                        orders: [
                            CampaignOrderItem(
                                id: "O1",
                                displayID: "BL-2604-017",
                                itemSummary: "香水 x1",
                                chargedAmount: 4_980,
                                receiptStatus: .pending
                            ),
                        ]
                    ),
                ]
            )
        )
    }
}

// MARK: - Private Method

private extension CampaignDetailViewStateTests {

    /// 對映開團 `C1` 的詳情狀態
    ///
    /// - Parameter state: 共用模組的詳情狀態
    /// - Returns: 畫面的值
    func makeViewState(_ state: Shared.CampaignDetailState) -> CampaignDetailViewState {
        CampaignDetailViewState(state, campaignID: "C1", reader: reader)
    }

    /// 建立指定內容的詳情狀態，沒有確認、寫入與通知
    ///
    /// - Parameter content: 詳情內容
    /// - Returns: 共用模組的詳情狀態
    func makeState(content: any Shared.CampaignDetailContent) -> Shared.CampaignDetailState {
        Shared.CampaignDetailState(
            content: content,
            isShowingUnpaidOnly: false,
            confirmation: nil,
            isWriting: false,
            notice: nil
        )
    }

    /// 建立讀到的開團，有一位客戶
    ///
    /// - Parameters:
    ///   - isSettled: 是否已結團
    ///   - isOrderReadFailed: 最近一次讀取訂單是否失敗
    ///   - hasFigures: 是否讀到過訂單
    /// - Returns: 讀到的詳情內容
    func makeLoaded(
        isSettled: Bool = false,
        isOrderReadFailed: Bool = false,
        hasFigures: Bool = true
    ) -> Shared.CampaignDetailContent.Loaded {
        Shared.CampaignDetailContent.Loaded(
            name: "四月韓國團",
            status: .CLOSED,
            isSettled: isSettled,
            openDateEpochMillis: 1_775_779_200_000,
            closeDateEpochMillis: 1_777_507_200_000,
            settledDateEpochMillis: nil,
            notes: "集運倉收滿即出。",
            reminderEpochMillis: 1_777_420_800_000,
            isOrderReadFailed: isOrderReadFailed,
            figures: hasFigures ? makeFigures() : nil
        )
    }

    /// 建立一位客戶的結算與分貨
    ///
    /// - Returns: 共用模組的結算與分貨
    func makeFigures() -> Shared.CampaignDetailFigures {
        Shared.CampaignDetailFigures(
            settlement: Shared.CampaignSettlement(
                receivables: "16780",
                receivedAmount: "11800",
                outstandingAmount: "4980",
                receivedRatio: 0.7,
                totalCost: "13425.5",
                profit: "3354.5",
                margin: "0.2",
                arrivedCount: 1,
                activeCount: 2,
                deliveryRatio: 0.5
            ),
            distribution: [makeItem()]
        )
    }

    /// 建立一位客戶的分貨列，有一筆訂單
    ///
    /// - Parameters:
    ///   - totalAmount: 應收金額的字串
    ///   - chargedAmount: 訂單收款金額的字串
    ///   - isFullyReceived: 是否全部已收款
    /// - Returns: 共用模組的分貨列
    func makeItem(
        totalAmount: String = "4980",
        chargedAmount: String = "4980",
        isFullyReceived: Bool = false
    ) -> Shared.CampaignDistributionItem {
        Shared.CampaignDistributionItem(
            customerName: "陳美惠",
            totalQuantity: 3,
            totalAmount: totalAmount,
            isFullyReceived: isFullyReceived,
            orders: [makeOrder(itemSummary: "香水 x1", chargedAmount: chargedAmount)]
        )
    }

    /// 建立一筆待收款的分貨訂單
    ///
    /// - Parameters:
    ///   - itemSummary: 商品摘要
    ///   - chargedAmount: 收款金額的字串
    /// - Returns: 共用模組的分貨訂單
    func makeOrder(
        itemSummary: String?,
        chargedAmount: String = "4980"
    ) -> Shared.CampaignOrderItem {
        Shared.CampaignOrderItem(
            orderId: "O1",
            displayId: "BL-2604-017",
            itemSummary: itemSummary,
            chargedAmount: chargedAmount,
            receiptStatus: .PENDING
        )
    }
}
