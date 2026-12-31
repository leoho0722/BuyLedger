//
//  OrderDetailViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderDetailViewState` 的單元測試，涵蓋詳情內容、刪除確認、通知與顯示文字的對映
@MainActor
struct OrderDetailViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的數值紀錄
    private let faults = EventLog()

    /// 對映使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "訂單詳情", record: { faults.append($0) })
    }

    /// 驗證載入中與失敗各是一種內容，寫入中、刪除確認與通知一併保留
    @Test("載入中與失敗各是一種內容，其餘欄位一併對映")
    func init_還沒有內容_分辨載入中與失敗() {
        // Given
        let loading = makeState(content: Shared.OrderDetailContent.Loading.shared)
        let failed = makeState(
            content: Shared.OrderDetailContent.Failed.shared,
            isSaving: true,
            isConfirmingDeletion: true,
            notice: .DELETE_FAILED
        )

        // When
        let loadingViewState = OrderDetailViewState(loading, reader: reader)
        let failedViewState = OrderDetailViewState(failed, reader: reader)

        // Then
        #expect(loadingViewState == .makeSample())
        #expect(loadingViewState.loadedContent == nil)
        #expect(
            failedViewState == .makeSample(
                content: .failed,
                isSaving: true,
                isConfirmingDeletion: true,
                notice: .deleteFailed
            )
        )
    }

    /// 驗證已讀到的訂單每個欄位都對映
    @Test("已讀到的訂單每個欄位都對映")
    func init_讀到訂單_每個欄位逐一對映() {
        // Given
        let state = makeState(
            content: Shared.OrderDetailContent.Loaded(detail: makeFullDetail())
        )

        // When
        let viewState = OrderDetailViewState(state, reader: reader)

        // Then
        #expect(viewState.loadedContent == expectedContent)
        #expect(faults.events == [])
    }

    /// 驗證沒有來源、無卡明細、成本拆解與備註的訂單，這些欄位都沒有值
    @Test("沒有來源、無卡、成本與備註時沒有值")
    func init_只有必要欄位_選填欄位沒有值() {
        // Given
        let state = makeState(
            content: Shared.OrderDetailContent.Loaded(detail: makeMinimalDetail())
        )

        // When
        let content = OrderDetailViewState(state, reader: reader).loadedContent

        // Then
        #expect(content?.orderSource == nil)
        #expect(content?.cardless == nil)
        #expect(content?.costBreakdown == nil)
        #expect(content?.notes == nil)
        #expect(content?.financials.margin == nil)
        #expect(faults.events == [])
    }

    /// 驗證讀不懂的金額與毛利率沒有值而不是 0，每個欄位各記一次紀錄
    @Test("讀不懂的數值沒有值並記下欄位名稱")
    func init_讀不懂的數值_沒有值並記下欄位名稱() {
        // Given
        let detail = makeUnreadableDetail()

        // When
        let content = OrderDetailContent(detail, reader: reader)

        // Then
        #expect(
            [
                content.financials.revenue,
                content.financials.totalCost,
                content.financials.fees,
                content.financials.profit,
                content.financials.margin,
                content.cardless?.deductionAmount,
                content.cardless?.supplementAmount,
                content.costBreakdown?.totalCost,
                content.costBreakdown?.components.first?.amount,
                content.items.first?.subtotal,
            ].allSatisfy { $0 == nil }
        )
        #expect(
            Set(faults.events) == [
                "訂單詳情的欄位讀不懂：financials.revenue",
                "訂單詳情的欄位讀不懂：financials.totalCost",
                "訂單詳情的欄位讀不懂：financials.fees",
                "訂單詳情的欄位讀不懂：financials.profit",
                "訂單詳情的欄位讀不懂：financials.margin",
                "訂單詳情的欄位讀不懂：cardless.deductionAmount",
                "訂單詳情的欄位讀不懂：cardless.supplementAmount",
                "訂單詳情的欄位讀不懂：costBreakdown.totalCost",
                "訂單詳情的欄位讀不懂：costBreakdown.components.amount",
                "訂單詳情的欄位讀不懂：items.subtotal",
            ]
        )
        #expect(faults.events.count == 10)
    }

    /// 驗證詳情還在時由詳情顯示通知，要關閉時不顯示，避免關閉前後各顯示一次
    ///
    /// - Parameters:
    ///   - isClosing: 詳情是否要關閉
    ///   - expected: 詳情要顯示的通知
    @Test(
        "詳情要關閉時不顯示通知",
        arguments: zip([false, true], [OrderDetailNotice.removedElsewhere, nil])
    )
    func init_有通知_要關閉時不顯示(isClosing: Bool, expected: OrderDetailNotice?) {
        // Given
        let state = makeState(
            content: Shared.OrderDetailContent.Loaded(detail: makeMinimalDetail()),
            notice: .REMOVED_ELSEWHERE,
            isClosing: isClosing
        )

        // When
        let viewState = OrderDetailViewState(state, reader: reader)

        // Then
        #expect(viewState.notice == expected)
        #expect(viewState.isPresentingModal == (expected != nil))
    }

    // spectra-scenario: interface-consistency / Order deletion confirmation names the customer
    /// 驗證詢問刪除時內文以客戶名稱指出訂單、不含訂單編號，沒有在詢問時沒有內文
    ///
    /// - Throws: 詢問刪除卻沒有內文時由 `#require` 丟出
    @Test("刪除確認以客戶名稱指出訂單")
    func deletionMessage_詢問刪除_帶入客戶名稱() throws {
        // Given
        let content = OrderDetailViewState.Content.loaded(expectedContent)
        let confirming = OrderDetailViewState.makeSample(
            content: content,
            isConfirmingDeletion: true
        )
        let idle = OrderDetailViewState.makeSample(content: content)

        // When
        let message = try #require(confirming.deletionMessage)
        let text = AppLanguage.traditionalChinese.resolve(message)

        // Then
        #expect(text == "刪除「陳美惠」的這筆訂單後無法復原。")
        #expect(confirming.isPresentingModal)
        #expect(idle.deletionMessage == nil)
        #expect(!idle.isPresentingModal)
    }

    /// 驗證來源、類別與開團有內容時以頓號串接，沒有時來源與類別顯示空狀態符號、開團沒有文字
    @Test("來源與類別沒有內容時顯示空狀態符號，開團沒有文字")
    func displayText_有無內容_串接或顯示空狀態() {
        // Given
        let full = OrderDetailContent(makeFullDetail(), reader: reader)
        let minimal = OrderDetailContent(makeMinimalDetail(), reader: reader)

        // When
        let texts = [full, minimal].map {
            [$0.orderSourceText, $0.categoriesText, $0.campaignNamesText]
        }

        // Then
        #expect(
            texts == [
                ["蝦皮", "美妝、服飾", "四月韓國團、五月日本團"],
                ["—", "—", nil],
            ]
        )
    }

    /// 驗證關閉要求與通知各對映成一種輸出
    @Test("關閉要求與通知各對映成一種輸出")
    func output_關閉與通知_逐一對映() {
        // Given
        let outputs: [any Shared.OrderDetailOutput] = [
            Shared.OrderDetailOutput.NoticeRaised(notice: .REMOVED_ELSEWHERE),
            Shared.OrderDetailOutput.CloseRequested.shared,
        ]

        // When
        let mapped = outputs.map { OrderDetailViewOutput($0) }

        // Then
        #expect(mapped == [.noticeRaised(.removedElsewhere), .closeRequested])
    }
}

// MARK: - Nested Types

private extension OrderDetailViewStateTests {

    /// 共用模組的訂單詳情型別所在的命名空間
    typealias Shared = SharedPresentation.orderdetail
}

// MARK: - Computed Properties

private extension OrderDetailViewStateTests {

    /// `makeFullDetail()` 對映後的值
    var expectedContent: OrderDetailContent {
        OrderDetailContent(
            id: "BL-2604-017-ABCDEF",
            displayID: "BL-2604-017",
            customerName: "陳美惠",
            status: .shipping,
            date: Date(timeIntervalSince1970: 1_777_507_200),
            currencyCode: "KRW",
            orderSource: "蝦皮",
            categories: ["美妝", "服飾"],
            campaignNames: ["四月韓國團", "五月日本團"],
            financials: OrderDetailFinancials(
                revenue: 4_980,
                totalCost: Decimal(literal: "5375.5"),
                fees: Decimal(literal: "59.5"),
                profit: Decimal(literal: "-395.5"),
                isProfitNegative: true,
                margin: Decimal(literal: "-0.0794")
            ),
            cardless: OrderDetailCardless(deductionAmount: 300, supplementAmount: 50),
            costBreakdown: OrderDetailCostBreakdown(
                totalCost: Decimal(literal: "5375.5"),
                components: [
                    OrderDetailCostComponent(id: "itemCost", kind: .itemCost, amount: 5_316),
                    OrderDetailCostComponent(
                        id: "fee-刷卡手續費",
                        kind: .fee(name: "刷卡手續費", index: 0),
                        amount: Decimal(literal: "59.5")
                    ),
                ]
            ),
            items: [
                OrderDetailItem(id: "I1", name: "香水", quantity: 2, subtotal: 95_000),
                OrderDetailItem(id: "I2", name: "外套", quantity: 1, subtotal: 18_700),
            ],
            notes: "到貨後先拍照。",
            statusOptions: [.confirmed, .shipping],
            canMerge: true
        )
    }
}

// MARK: - Private Method

private extension OrderDetailViewStateTests {

    /// 建立詳情狀態
    ///
    /// - Parameters:
    ///   - content: 詳情內容
    ///   - isSaving: 是否正在變更狀態或刪除
    ///   - isConfirmingDeletion: 是否正在詢問要不要刪除
    ///   - notice: 要告知使用者的事
    ///   - isClosing: 詳情是否要關閉
    /// - Returns: 共用模組的詳情狀態
    func makeState(
        content: any Shared.OrderDetailContent,
        isSaving: Bool = false,
        isConfirmingDeletion: Bool = false,
        notice: Shared.OrderDetailNotice? = nil,
        isClosing: Bool = false
    ) -> Shared.OrderDetailState {
        Shared.OrderDetailState(
            content: content,
            isSaving: isSaving,
            isConfirmingDeletion: isConfirmingDeletion,
            notice: notice,
            isClosing: isClosing
        )
    }

    /// 建立每個欄位都有值而且各不相同的訂單
    ///
    /// - Returns: 共用模組的詳情內容
    func makeFullDetail() -> Shared.OrderDetailData {
        Shared.OrderDetailData(
            id: "BL-2604-017-ABCDEF",
            displayId: "BL-2604-017",
            customerName: "陳美惠",
            status: .SHIPPING,
            dateEpochMillis: 1_777_507_200_000,
            currencyCode: "KRW",
            orderSource: "蝦皮",
            categories: ["美妝", "服飾"],
            campaignNames: ["四月韓國團", "五月日本團"],
            financials: Shared.OrderDetailFinancials(
                revenue: "4980",
                totalCost: "5375.5",
                fees: "59.5",
                profit: "-395.5",
                isProfitNegative: true,
                margin: "-0.0794"
            ),
            cardless: Shared.OrderDetailCardless(
                deductionAmount: "300",
                supplementAmount: "50"
            ),
            costBreakdown: Shared.OrderDetailCostBreakdown(
                totalCost: "5375.5",
                components: [
                    makeCostComponent(
                        identifier: "itemCost",
                        kind: Shared.OrderDetailCostKind.ItemCost.shared,
                        amount: "5316"
                    ),
                    makeCostComponent(
                        identifier: "fee-刷卡手續費",
                        kind: Shared.OrderDetailCostKind.Fee(name: "刷卡手續費", index: 0),
                        amount: "59.5"
                    ),
                ]
            ),
            items: [
                Shared.OrderDetailItem(id: "I1", name: "香水", quantity: 2, subtotal: "95000"),
                Shared.OrderDetailItem(id: "I2", name: "外套", quantity: 1, subtotal: "18700"),
            ],
            notes: "到貨後先拍照。",
            statusOptions: [
                SharedPresentation.OrderStatusOption(status: .CONFIRMED),
                SharedPresentation.OrderStatusOption(status: .SHIPPING),
            ],
            canMerge: true
        )
    }

    /// 建立選填欄位都沒有值的訂單
    ///
    /// - Returns: 共用模組的詳情內容
    func makeMinimalDetail() -> Shared.OrderDetailData {
        makeDetail(
            financials: Shared.OrderDetailFinancials(
                revenue: "0",
                totalCost: "0",
                fees: "0",
                profit: "0",
                isProfitNegative: false,
                margin: nil
            )
        )
    }

    /// 建立每個數值都讀不懂的訂單
    ///
    /// - Returns: 共用模組的詳情內容
    func makeUnreadableDetail() -> Shared.OrderDetailData {
        makeDetail(
            financials: Shared.OrderDetailFinancials(
                revenue: "1,000",
                totalCost: "",
                fees: "x",
                profit: "NaN",
                isProfitNegative: false,
                margin: "20%"
            ),
            cardless: Shared.OrderDetailCardless(deductionAmount: "x", supplementAmount: "x"),
            costBreakdown: Shared.OrderDetailCostBreakdown(
                totalCost: "x",
                components: [
                    makeCostComponent(
                        identifier: "itemCost",
                        kind: Shared.OrderDetailCostKind.ItemCost.shared,
                        amount: "x"
                    ),
                ]
            ),
            items: [Shared.OrderDetailItem(id: "I1", name: "香水", quantity: 1, subtotal: "x")]
        )
    }

    /// 建立已確認、沒有來源與名稱的訂單，金額與商品由參數決定
    ///
    /// - Parameters:
    ///   - financials: 獲利與收款摘要
    ///   - cardless: 無卡明細
    ///   - costBreakdown: 成本拆解
    ///   - items: 商品明細
    /// - Returns: 共用模組的詳情內容
    func makeDetail(
        financials: Shared.OrderDetailFinancials,
        cardless: Shared.OrderDetailCardless? = nil,
        costBreakdown: Shared.OrderDetailCostBreakdown? = nil,
        items: [Shared.OrderDetailItem] = []
    ) -> Shared.OrderDetailData {
        Shared.OrderDetailData(
            id: "O1",
            displayId: "O1",
            customerName: "陳美惠",
            status: .CONFIRMED,
            dateEpochMillis: 0,
            currencyCode: "TWD",
            orderSource: nil,
            categories: [],
            campaignNames: [],
            financials: financials,
            cardless: cardless,
            costBreakdown: costBreakdown,
            items: items,
            notes: nil,
            statusOptions: [SharedPresentation.OrderStatusOption(status: .CONFIRMED)],
            canMerge: false
        )
    }

    /// 建立共用模組的成本項目
    ///
    /// - Parameters:
    ///   - identifier: 識別字串
    ///   - kind: 項目的種類
    ///   - amount: 金額的字串
    /// - Returns: 共用模組的成本項目
    func makeCostComponent(
        identifier: String,
        kind: any Shared.OrderDetailCostKind,
        amount: String
    ) -> Shared.OrderDetailCostComponent {
        Shared.OrderDetailCostComponent(identifier: identifier, kind: kind, amount: amount)
    }
}
