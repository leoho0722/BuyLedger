//
//  OrderMergeViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// 合併流程各層內容的單元測試，涵蓋候選區段、候選列、照片挑選與說明文字
///
/// - Note: 整個合併狀態只有共用模組能建立，由 `OrderMergeStoreFactoryTests` 以真的 Store 驗證
@MainActor
struct OrderMergeViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的數值紀錄
    private let faults = EventLog()

    /// 對映使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "合併流程", record: { faults.append($0) })
    }

    /// 驗證載入中與失敗各是一種內容，沒有候選訂單時是空的清單而不是載入中
    @Test("載入中、失敗與沒有候選訂單各是一種內容")
    func content_沒有候選訂單_分辨載入中與失敗() {
        // Given
        let contents: [any Shared.OrderMergeContent] = [
            Shared.OrderMergeContent.Loading.shared,
            Shared.OrderMergeContent.Failed.shared,
            Shared.OrderMergeContent.Loaded(sections: []),
        ]

        // When
        let mapped = contents.map { OrderMergeViewState.Content($0, reader: reader) }

        // Then
        #expect(mapped == [.loading, .failed, .loaded([])])
    }

    // spectra-scenario: order-merge / Candidates are grouped by date sections
    /// 驗證四種日期各對映成區段標題，候選訂單的每個欄位與篩選說明都對映
    @Test("四種日期、候選訂單與篩選說明逐一對映")
    func content_讀到候選訂單_每個欄位逐一對映() {
        // Given
        let notice = Shared.OrderMergeFilterNotice(currencyCode: "JPY", customerName: "陳美惠")
        let content = Shared.OrderMergeContent.Loaded(sections: [
            makeSection(dayKind: .TODAY, dayStart: 4_000, candidates: [makeCandidate()]),
            makeSection(dayKind: .YESTERDAY, dayStart: 3_000),
            makeSection(dayKind: .SAME_YEAR, dayStart: 2_000),
            makeSection(dayKind: .OTHER_YEAR, dayStart: 1_000, filterNotice: notice),
        ])

        // When
        let mapped = OrderMergeViewState.Content(content, reader: reader)

        // Then
        #expect(
            mapped == .loaded([
                OrderMergeSection(
                    id: Date(timeIntervalSince1970: 4),
                    title: .today,
                    candidates: [
                        OrderMergeCandidate(
                            id: "O2",
                            customerName: "陳美惠",
                            itemSummary: "藍牙耳機 x2\n保護殼 x1",
                            categories: ["3C"],
                            chargedAmount: .literal("4980.5"),
                            date: Date(timeIntervalSince1970: 1_777_507_200)
                        ),
                    ],
                    filterNotice: nil
                ),
                OrderMergeSection(
                    id: Date(timeIntervalSince1970: 3),
                    title: .yesterday,
                    candidates: [],
                    filterNotice: nil
                ),
                OrderMergeSection(
                    id: Date(timeIntervalSince1970: 2),
                    title: .sameYear(Date(timeIntervalSince1970: 2)),
                    candidates: [],
                    filterNotice: nil
                ),
                OrderMergeSection(
                    id: Date(timeIntervalSince1970: 1),
                    title: .otherYear(Date(timeIntervalSince1970: 1)),
                    candidates: [],
                    filterNotice: OrderMergeSection.FilterNotice(
                        currencyCode: "JPY",
                        customerName: "陳美惠"
                    )
                ),
            ])
        )
        #expect(faults.events == [])
        #expect(Shared.OrderMergeDayKind.allCases.count == 4)
    }

    // spectra-scenario: order-merge / Candidate row shows the item summary
    // spectra-scenario: order-row-summary / Charged-amount variant
    /// 驗證候選列列出每項商品與客戶實付；沒有商品時使用訂單清單的文字，讀不懂的金額沒有值
    @Test("候選列顯示商品摘要與客戶實付")
    func rowContent_有無商品與金額_顯示摘要與客戶實付() {
        // Given
        let readable = OrderMergeCandidate(makeCandidate(), reader: reader)
        let unreadable = OrderMergeCandidate(
            makeCandidate(itemSummary: nil, chargedAmount: "4,980"),
            reader: reader
        )

        // When
        let contents = [readable, unreadable].map(\.rowContent)

        // Then
        #expect(
            contents == [
                makeRowContent(
                    itemSummary: "藍牙耳機 x2\n保護殼 x1",
                    chargedAmount: .literal("4980.5")
                ),
                makeRowContent(itemSummary: LedgerOrder.emptyItemSummary, chargedAmount: nil),
            ]
        )
        #expect(faults.events == ["合併流程的欄位讀不懂：sections.candidates.chargedAmount"])
    }

    /// 驗證選擇訂單時沒有照片可挑，挑選照片時每張的所屬訂單、雜湊、勾選與上限都對映
    @Test("挑選照片的步驟保留每張的所屬訂單、雜湊、勾選與上限")
    func step_兩種步驟_逐一對映() {
        // Given
        let selectPhotos = Shared.OrderMergeStep.SelectPhotos(
            photos: [
                Shared.OrderMergePhoto(orderId: "A", sha256: "aa", byteCount: 1, isSelected: true),
                Shared.OrderMergePhoto(orderId: "B", sha256: "aa", byteCount: 1, isSelected: false),
                Shared.OrderMergePhoto(orderId: "B", sha256: "bb", byteCount: 2, isSelected: true),
            ],
            maximumCount: 5
        )

        // When
        let selectingCandidate = OrderMergeViewState.makeSample(
            step: OrderMergeViewState.Step(Shared.OrderMergeStep.SelectCandidate.shared)
        )
        let selectingPhotos = OrderMergeViewState.makeSample(
            step: OrderMergeViewState.Step(selectPhotos)
        )

        // Then
        let expected = OrderMergePhotoSelection(
            photos: [
                OrderMergePhotoSelection.Photo(orderID: "A", sha256: "aa", isSelected: true),
                OrderMergePhotoSelection.Photo(orderID: "B", sha256: "aa", isSelected: false),
                OrderMergePhotoSelection.Photo(orderID: "B", sha256: "bb", isSelected: true),
            ],
            maximumCount: 5
        )
        #expect(selectingCandidate.step == .selectCandidate)
        #expect(selectingCandidate.photoSelection == nil)
        #expect(selectingPhotos.photoSelection == expected)
        #expect(expected.selectedCount == 2)
    }

    /// 驗證照片說明帶入總數、上限與已選張數，篩選說明帶入幣別與客戶
    @Test("照片與篩選的說明帶入張數、幣別與客戶")
    func message_照片與篩選_帶入數值() {
        // Given
        let selection = OrderMergePhotoSelection(
            photos: (0..<7).map {
                OrderMergePhotoSelection.Photo(
                    orderID: "A",
                    sha256: "\($0)",
                    isSelected: $0 < 3
                )
            },
            maximumCount: 5
        )
        let notice = OrderMergeSection.FilterNotice(currencyCode: "JPY", customerName: "陳美惠")

        // When
        let texts = [selection.message, notice.message].map {
            AppLanguage.traditionalChinese.resolve($0)
        }

        // Then
        #expect(
            texts == [
                "兩筆訂單共有 7 張照片，超過上限 5 張；請勾選要保留的照片 (已選 3/5)，按「繼續」帶入合併後的新訂單。",
                "僅列出與主訂單同幣別 (JPY)、同客戶「陳美惠」的訂單；選擇後會以兩筆訂單整合的資料開啟確認表單。",
            ]
        )
    }

    /// 驗證只有通知正在呈現時才算有 alert
    @Test("有通知時才算正在呈現 alert")
    func isPresentingModal_有無通知_反映通知() {
        // Given
        let states = [
            OrderMergeViewState.makeSample(),
            .makeSample(notice: .sourcesChanged),
        ]

        // When
        let isPresenting = states.map(\.isPresentingModal)

        // Then
        #expect(isPresenting == [false, true])
    }
}

// MARK: - Nested Types

private extension OrderMergeViewStateTests {

    /// 共用模組的合併流程型別所在的命名空間
    typealias Shared = SharedPresentation.ordermerge
}

// MARK: - Private Method

private extension OrderMergeViewStateTests {

    /// 建立一天的候選區段
    ///
    /// - Parameters:
    ///   - dayKind: 這一天和今天的關係
    ///   - dayStart: 這一天開始的毫秒數
    ///   - candidates: 當天的候選訂單
    ///   - filterNotice: 篩選條件的說明
    /// - Returns: 共用模組的候選區段
    func makeSection(
        dayKind: Shared.OrderMergeDayKind,
        dayStart: Int64,
        candidates: [Shared.OrderMergeCandidate] = [],
        filterNotice: Shared.OrderMergeFilterNotice? = nil
    ) -> Shared.OrderMergeSection {
        Shared.OrderMergeSection(
            dayKind: dayKind,
            dayStartEpochMillis: dayStart,
            candidates: candidates,
            filterNotice: filterNotice
        )
    }

    /// 建立一筆候選訂單
    ///
    /// - Parameters:
    ///   - itemSummary: 商品摘要
    ///   - chargedAmount: 客戶實付金額的字串
    /// - Returns: 共用模組的候選訂單
    func makeCandidate(
        itemSummary: String? = "藍牙耳機 x2\n保護殼 x1",
        chargedAmount: String = "4980.5"
    ) -> Shared.OrderMergeCandidate {
        Shared.OrderMergeCandidate(
            id: "O2",
            customerName: "陳美惠",
            itemSummary: itemSummary,
            categories: ["3C"],
            chargedAmount: chargedAmount,
            dateEpochMillis: 1_777_507_200_000
        )
    }

    /// 建立 `makeCandidate(itemSummary:chargedAmount:)` 對應的訂單列內容
    ///
    /// - Parameters:
    ///   - itemSummary: 商品摘要
    ///   - chargedAmount: 客戶實付金額
    /// - Returns: 訂單列顯示的值
    func makeRowContent(itemSummary: String, chargedAmount: Decimal?) -> OrderRowContent {
        OrderRowContent(
            customerName: "陳美惠",
            date: Date(timeIntervalSince1970: 1_777_507_200),
            itemSummary: itemSummary,
            categories: ["3C"],
            trailing: .chargedAmount(chargedAmount)
        )
    }
}
