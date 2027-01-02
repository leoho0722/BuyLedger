//
//  QuoteViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `QuoteViewState` 的單元測試，涵蓋共用狀態的對映、焦點規則、輸入欄的意圖與在地化文字
struct QuoteViewStateTests {

    // MARK: - Properties

    /// 依畫面順序逐一驗證的六個輸入欄，最後一個是費用清單內的費用數值欄
    private static let focusFields: [QuoteViewState.FocusedField] = [
        .itemPrice,
        .foreignDomesticShipping,
        .domesticShippingTWD,
        .internationalShippingTWD,
        .targetMarginPercent,
        .feeValue(name: "平台手續費"),
    ]

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    @MainActor
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "報價頁", record: { faults.append($0) })
    }

    /// 驗證輸入、選項與費用逐欄對映，五個金額各自讀進自己的欄位
    @Test("輸入、選項與費用逐欄對映成畫面值")
    @MainActor
    func init_已選來源與費用_欄位逐一對映() {
        // Given
        let state = makeState(
            rateStatus: SharedPresentation.quote.QuoteRateStatus.Usable.shared,
            amounts: SharedPresentation.quote.QuoteAmounts(
                itemPrice: "2500.5",
                foreignDomesticShipping: "30",
                domesticShippingTwd: "40",
                internationalShippingTwd: "100",
                targetMarginPercent: "25"
            ),
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            fees: [
                SharedPresentation.quote.QuoteFee(
                    name: "平台手續費",
                    calculation: .RATE,
                    value: "4.56"
                ),
                SharedPresentation.quote.QuoteFee(
                    name: "包材費",
                    calculation: .FIXED_AMOUNT,
                    value: "30"
                ),
            ],
            estimate: SharedPresentation.quote.QuoteEstimate.ShareUnavailable.shared
        )

        // When
        let viewState = QuoteViewState(state, reader: reader)

        // Then
        #expect(
            viewState == QuoteViewState(
                itemPrice: Decimal(literal: "2500.5"),
                foreignDomesticShipping: 30,
                domesticShippingTWD: 40,
                internationalShippingTWD: 100,
                targetMarginPercent: 25,
                rateStatus: .usable,
                fromCurrencyCode: "KRW",
                availableCurrencyCodes: ["TWD", "KRW"],
                orderSource: "蝦皮",
                orderSourceOptions: ["蝦皮", "賣貨便"],
                paymentMethod: "信用卡",
                paymentMethodOptions: ["信用卡"],
                isPaymentMethodSelectable: true,
                fees: [
                    QuoteFeeItem(
                        name: "平台手續費",
                        calculation: .rate,
                        value: Decimal(literal: "4.56")
                    ),
                    QuoteFeeItem(name: "包材費", calculation: .fixedAmount, value: 30),
                ],
                feeItemOptions: ["代購費"],
                estimate: .shareUnavailable,
                presentedPicker: nil
            )
        )
        #expect(viewState.fees.map(\.id) == ["平台手續費", "包材費"])
        #expect(faults.events == [])
    }

    // spectra-scenario: quote-pricing-formula / The payment method waits for the order source
    /// 驗證還沒選訂單來源時，付款方式標示為不可選擇
    @Test("還沒選訂單來源時付款方式不可選擇")
    @MainActor
    func init_還沒選訂單來源_付款方式不可選擇() {
        // Given
        let state = makeState(orderSource: "")

        // When
        let viewState = QuoteViewState(state, reader: .failingOnUnreadable)

        // Then
        #expect(viewState.orderSource == "")
        #expect(!viewState.isPaymentMethodSelectable)
    }

    /// 驗證共用模組的四種選擇器各對映成畫面的選擇器
    @Test("四種選擇器各自對映")
    @MainActor
    func init_四種選擇器_對映成畫面的選擇器() {
        // Given
        let states = [
            makeState(presentedPicker: .CURRENCY),
            makeState(presentedPicker: .ORDER_SOURCE),
            makeState(presentedPicker: .PAYMENT_METHOD),
            makeState(presentedPicker: .FEE_ITEM),
            makeState(presentedPicker: nil),
        ]

        // When
        let pickers = states.map {
            QuoteViewState($0, reader: .failingOnUnreadable).presentedPicker
        }

        // Then
        #expect(pickers == [.currency, .orderSource, .paymentMethod, .feeItem, nil])
    }

    /// 驗證任一個選擇器開啟時都算正在呈現，讓其他提示等它關閉
    @Test("任一個選擇器開啟都算正在呈現")
    func isPresentingModal_各種選擇器_只有都沒有時為否() {
        // Given
        let viewStates = [
            QuoteViewState.makeSample(presentedPicker: .currency),
            .makeSample(presentedPicker: .orderSource),
            .makeSample(presentedPicker: .paymentMethod),
            .makeSample(presentedPicker: .feeItem),
            .sample,
        ]

        // When
        let results = viewStates.map(\.isPresentingModal)

        // Then
        #expect(results == [true, true, true, true, false])
    }

    // spectra-scenario: content-truthfulness / A dependent screen explains and offers retry
    // spectra-scenario: network-error-handling / User-facing text is unaffected by the wrapped error
    /// 驗證每一種匯率不可用的原因都對映成這一頁自己的說明；沒有失敗類別代表匯率裡沒有這個幣別，後端不會回報的類別使用通用說明
    ///
    /// - Parameter scenario: 不可用的原因與預期的文字
    /// - Throws: 沒有說明時由 `#require` 丟出
    @Test("每一種匯率不可用的原因顯示對應的說明", arguments: [
        UnavailableScenario(
            error: nil,
            key: "quote.calculator.message.exchangeRateUnavailable",
            expected: "尚無可用匯率資料，暫時無法試算。"
        ),
        UnavailableScenario(
            error: .transport(underlying: TestErrors().makeUnderlyingError(message: "連線失敗")),
            key: "quote.calculator.message.networkErrorOccurred",
            expected: "網路連線異常，目前無法計算建議售價。"
        ),
        UnavailableScenario(
            error: .http(statusCode: 503),
            key: "quote.calculator.message.httpErrorCode",
            expected: "匯率 API 回應 HTTP 503，目前無法計算建議售價。"
        ),
        UnavailableScenario(
            error: .decoding(underlying: TestErrors().makeUnderlyingError(message: "欄位缺漏")),
            key: "quote.calculator.message.exchangerateDataInvalid",
            expected: "匯率資料格式異常，目前無法計算建議售價。"
        ),
        UnavailableScenario(
            error: .appVerificationFailed(underlying: nil),
            key: "quote.calculator.message.appVerificationFailed",
            expected: "無法完成 App 驗證，目前無法計算建議售價。"
        ),
        UnavailableScenario(
            error: .permissionDenied,
            key: "quote.calculator.message.suggestedPriceUnavailable",
            expected: "目前無法計算建議售價，請稍後再試。"
        ),
        UnavailableScenario(
            error: .invalidKey,
            key: "quote.calculator.message.suggestedPriceUnavailable",
            expected: "目前無法計算建議售價，請稍後再試。"
        ),
        UnavailableScenario(
            error: .quotaExceeded,
            key: "quote.calculator.message.suggestedPriceUnavailable",
            expected: "目前無法計算建議售價，請稍後再試。"
        ),
        UnavailableScenario(
            error: .apiError(code: "unsupported-code"),
            key: "quote.calculator.message.suggestedPriceUnavailable",
            expected: "目前無法計算建議售價，請稍後再試。"
        ),
    ])
    @MainActor
    func rateUnavailableReason_匯率不可用_顯示對應說明(scenario: UnavailableScenario) throws {
        // Given
        let state = makeState(
            rateStatus: SharedPresentation.quote.QuoteRateStatus.Unavailable(
                failure: scenario.error?.sharedNetworkFailure
            )
        )

        // When
        let viewState = QuoteViewState(state, reader: .failingOnUnreadable)

        // Then
        let reason = try #require(viewState.rateUnavailableReason)
        #expect(reason.key == scenario.key)
        #expect(AppLanguage.traditionalChinese.resolve(reason) == scenario.expected)
        #expect(!viewState.isLoadingRates)
    }

    /// 驗證共用模組無法分類的失敗也有說明，不會停在沒有任何原因的畫面
    ///
    /// - Throws: 沒有說明時由 `#require` 丟出
    @Test("無法分類的失敗顯示通用說明")
    @MainActor
    func rateUnavailableReason_無法分類的失敗_顯示通用說明() throws {
        // Given
        let state = makeState(
            rateStatus: SharedPresentation.quote.QuoteRateStatus.Unavailable(
                failure: SharedCapabilities.NetworkFailure.Unclassified.shared
            )
        )

        // When
        let viewState = QuoteViewState(state, reader: .failingOnUnreadable)

        // Then
        let reason = try #require(viewState.rateUnavailableReason)
        #expect(reason.key == "quote.calculator.message.suggestedPriceUnavailable")
    }

    /// 驗證匯率載入中與可用時都沒有不可用的原因
    @Test("匯率載入中與可用時沒有不可用的原因")
    @MainActor
    func rateUnavailableReason_載入中或可用_沒有原因() {
        // Given
        let loading = makeState(
            rateStatus: SharedPresentation.quote.QuoteRateStatus.Loading.shared
        )
        let usable = makeState(rateStatus: SharedPresentation.quote.QuoteRateStatus.Usable.shared)

        // When
        let viewStates = [loading, usable].map { QuoteViewState($0, reader: .failingOnUnreadable) }

        // Then
        #expect(viewStates.map(\.isLoadingRates) == [true, false])
        #expect(viewStates.map(\.rateUnavailableReason) == [nil, nil])
    }

    // spectra-scenario: content-truthfulness / Quote shows an empty state without a usable rate
    /// 驗證三種算不出售價的結果都沒有建議售價而不是 0，只有比例用盡時標示沒有可用比例
    @Test("算不出售價時沒有建議售價")
    @MainActor
    func suggestedTWD_三種算不出的結果_沒有數字() {
        // Given
        let states = [
            makeState(estimate: SharedPresentation.quote.QuoteEstimate.RateUnavailable.shared),
            makeState(estimate: SharedPresentation.quote.QuoteEstimate.ShareUnavailable.shared),
            makeState(estimate: SharedPresentation.quote.QuoteEstimate.OutOfRange.shared),
        ]

        // When
        let viewStates = states.map { QuoteViewState($0, reader: .failingOnUnreadable) }

        // Then
        #expect(
            viewStates.map(\.estimate) == [.rateUnavailable, .shareUnavailable, .outOfRange]
        )
        #expect(viewStates.map(\.suggestedTWD) == [nil, nil, nil])
        #expect(viewStates.map(\.hasAvailableShare) == [true, false, true])
    }

    // spectra-scenario: content-truthfulness / Quote calculates normally when a rate is available
    /// 驗證算出的報價逐欄對映，四個固定區塊各有自己的標題與色調，四筆費用依明細順序輪流使用橘、粉紅、黃再回到橘
    ///
    /// - Throws: 沒有報價結果時由 `#require` 丟出
    @Test("成本明細的標題與色調依種類決定，費用輪流配色")
    @MainActor
    func init_算出售價_明細標題與色調依種類決定() throws {
        // Given
        let state = makeState(
            estimate: SharedPresentation.quote.QuoteEstimate.Available(
                suggestedTwd: "1750",
                profit: SharedPresentation.quote.QuoteProfit(
                    amountTwd: "525",
                    marginPercent: "30"
                ),
                costLines: makeCostLines(feeAmounts: ["1", "2", "3", "4"]),
                totalCostTwd: "1225"
            )
        )

        // When
        let viewState = QuoteViewState(state, reader: reader)

        // Then
        let result = try #require(availableResult(of: viewState))
        #expect(viewState.suggestedTWD == 1_750)
        #expect(result.profit == QuotePriceResult.Profit(amountTWD: 525, marginPercent: 30))
        #expect(result.totalCostTWD == 1_225)
        #expect(
            result.breakdownItems.map(\.id) == [
                "itemCost",
                "domesticShipping",
                "internationalShipping",
                "foreignDomesticShipping",
                "fee:費用1",
                "fee:費用2",
                "fee:費用3",
                "fee:費用4",
            ]
        )
        #expect(
            result.breakdownItems.map(\.title) == [
                .catalog("orders.detail.label.itemCost"),
                .catalog("quote.calculator.label.domesticShipping"),
                .catalog("orders.detail.label.internationalShipping"),
                .catalog("quote.calculator.label.localShipping"),
                .verbatim("費用1"),
                .verbatim("費用2"),
                .verbatim("費用3"),
                .verbatim("費用4"),
            ]
        )
        #expect(result.breakdownItems.map(\.value) == [1_000, 60, 100, 5, 1, 2, 3, 4])
        #expect(
            result.breakdownItems.map(\.share) == [0.8, 0.05, 0.08, 0.01, 0.02, 0.02, 0.02, 0.02]
        )
        #expect(
            result.breakdownItems.map(\.tone)
                == [.accent, .indigo, .purple, .teal, .orange, .pink, .yellow, .orange]
        )
        #expect(faults.events == [])
    }

    /// 驗證售價是 0 時沒有獲利，畫面不顯示估算
    ///
    /// - Throws: 沒有報價結果時由 `#require` 丟出
    @Test("售價是 0 時沒有獲利")
    @MainActor
    func init_售價是零_沒有獲利() throws {
        // Given
        let state = makeState(
            estimate: SharedPresentation.quote.QuoteEstimate.Available(
                suggestedTwd: "0",
                profit: nil,
                costLines: [],
                totalCostTwd: "0"
            )
        )

        // When
        let viewState = QuoteViewState(state, reader: .failingOnUnreadable)

        // Then
        let result = try #require(availableResult(of: viewState))
        #expect(viewState.suggestedTWD == 0)
        #expect(result.profit == nil)
    }

    /// 驗證每個數值格式錯誤時都沒有值而不是 0，每個欄位各記一筆只有欄位名稱的紀錄
    ///
    /// - Throws: 沒有報價結果時由 `#require` 丟出
    @Test("數值格式錯誤時沒有值，紀錄只寫欄位名稱")
    @MainActor
    func init_數值格式錯誤_沒有值並只記欄位名稱() throws {
        // Given
        let state = makeState(
            amounts: SharedPresentation.quote.QuoteAmounts(
                itemPrice: "1,1",
                foreignDomesticShipping: "2,2",
                domesticShippingTwd: "3,3",
                internationalShippingTwd: "4,4",
                targetMarginPercent: "5,5"
            ),
            fees: [
                SharedPresentation.quote.QuoteFee(
                    name: "平台手續費",
                    calculation: .RATE,
                    value: "6,6"
                ),
            ],
            estimate: SharedPresentation.quote.QuoteEstimate.Available(
                suggestedTwd: "7,7",
                profit: SharedPresentation.quote.QuoteProfit(
                    amountTwd: "8,8",
                    marginPercent: "9,9"
                ),
                costLines: [
                    SharedPresentation.quote.QuoteCostLine(
                        id: "itemCost",
                        kind: SharedPresentation.quote.QuoteCostKind.ItemCost.shared,
                        amountTwd: "0,1",
                        share: 1
                    ),
                ],
                totalCostTwd: "0,2"
            )
        )

        // When
        let viewState = QuoteViewState(state, reader: reader)

        // Then
        let result = try #require(availableResult(of: viewState))
        #expect(Self.focusFields.map { viewState.value(of: $0) } == [nil, nil, nil, nil, nil, nil])
        #expect(result.suggestedTWD == nil)
        #expect(result.profit == QuotePriceResult.Profit(amountTWD: nil, marginPercent: nil))
        #expect(result.breakdownItems.map(\.value) == [nil])
        #expect(result.totalCostTWD == nil)
        let expectedFields: Set = [
            "itemPrice",
            "foreignDomesticShipping",
            "domesticShippingTwd",
            "internationalShippingTwd",
            "targetMarginPercent",
            "fees.value",
            "suggestedTwd",
            "profit.amountTwd",
            "profit.marginPercent",
            "costLines.amountTwd",
            "totalCostTwd",
        ]
        #expect(faults.events.count == expectedFields.count)
        #expect(Set(faults.events) == Set(expectedFields.map { "報價頁的欄位讀不懂：\($0)" }))
    }

    /// 驗證任何金額、匯率或報價結果改變時，六個輸入欄的焦點都不動
    ///
    /// - Parameter field: 改變之前聚焦的輸入欄
    @Test("內容改變時每個輸入欄的焦點都不動", arguments: Self.focusFields)
    func resolvedFocus_內容改變_焦點不動(field: QuoteViewState.FocusedField) {
        // Given
        let fees = [QuoteFeeItem(name: "平台手續費", calculation: .rate, value: 5)]
        let previous = QuoteViewState.makeSample(rateStatus: .loading, fees: fees)
        let current = QuoteViewState.makeSample(
            itemPrice: 1_000,
            targetMarginPercent: 30,
            fees: fees,
            estimate: .shareUnavailable
        )

        // When
        let resolved = current.resolvedFocus(from: previous, current: field)

        // Then
        #expect(resolved == field)
    }

    /// 驗證沒有聚焦時，內容改變不會自己聚焦
    @Test("沒有聚焦時不會自己聚焦")
    func resolvedFocus_沒有焦點_維持沒有焦點() {
        // Given
        let previous = QuoteViewState.makeSample()
        let current = QuoteViewState.makeSample(itemPrice: 1_000)

        // When
        let resolved = current.resolvedFocus(from: previous, current: nil)

        // Then
        #expect(resolved == nil)
    }

    /// 驗證正在輸入的費用被刪除時清除焦點，刪除其他費用時保留焦點
    ///
    /// - Parameter scenario: 刪除後剩下的費用與預期的焦點
    @Test("只有正在輸入的費用被刪除時清除焦點", arguments: [
        FeeDeletionScenario(remainingFeeName: "包材費", expectedFocus: nil),
        FeeDeletionScenario(
            remainingFeeName: "平台手續費",
            expectedFocus: .feeValue(name: "平台手續費")
        ),
    ])
    func resolvedFocus_刪除費用_只清除消失的欄位(scenario: FeeDeletionScenario) {
        // Given
        let previous = QuoteViewState.makeSample(
            fees: ["平台手續費", "包材費"].map {
                QuoteFeeItem(name: $0, calculation: .rate, value: 5)
            }
        )
        let current = QuoteViewState.makeSample(
            fees: [
                QuoteFeeItem(name: scenario.remainingFeeName, calculation: .rate, value: 5),
            ]
        )

        // When
        let resolved = current.resolvedFocus(from: previous, current: .feeValue(name: "平台手續費"))

        // Then
        #expect(resolved == scenario.expectedFocus)
    }

    /// 驗證開啟四種選擇器的任何一種都收起鍵盤
    ///
    /// - Parameter picker: 開啟的選擇器
    @Test(
        "開啟任何選擇器都收起鍵盤",
        arguments: [
            QuoteViewState.Picker.currency,
            .orderSource,
            .paymentMethod,
            .feeItem,
        ]
    )
    func resolvedFocus_開啟選擇器_清除焦點(picker: QuoteViewState.Picker) {
        // Given
        let previous = QuoteViewState.makeSample()
        let current = QuoteViewState.makeSample(presentedPicker: picker)

        // When
        let resolved = current.resolvedFocus(from: previous, current: .itemPrice)

        // Then
        #expect(resolved == nil)
    }

    /// 驗證六個輸入欄寫入新值時，各自送出帶有欄位與正規化十進位字串的意圖
    ///
    /// - Parameter scenario: 輸入欄與預期的意圖內容
    @Test("每個輸入欄送出自己的意圖", arguments: [
        ChangeIntentScenario(field: .itemPrice, expected: "amount:ITEM_PRICE:12.5"),
        ChangeIntentScenario(
            field: .foreignDomesticShipping,
            expected: "amount:FOREIGN_DOMESTIC_SHIPPING:12.5"
        ),
        ChangeIntentScenario(
            field: .domesticShippingTWD,
            expected: "amount:DOMESTIC_SHIPPING_TWD:12.5"
        ),
        ChangeIntentScenario(
            field: .internationalShippingTWD,
            expected: "amount:INTERNATIONAL_SHIPPING_TWD:12.5"
        ),
        ChangeIntentScenario(
            field: .targetMarginPercent,
            expected: "amount:TARGET_MARGIN_PERCENT:12.5"
        ),
        ChangeIntentScenario(field: .feeValue(name: "平台手續費"), expected: "fee:平台手續費:12.5"),
    ])
    func changeIntent_各個輸入欄_帶出欄位與正規化字串(scenario: ChangeIntentScenario) {
        // Given
        let value = Decimal(literal: "12.50")

        // When
        let intent = scenario.field.changeIntent(value: value)

        // Then
        #expect(describe(intent) == scenario.expected)
    }

    // spectra-scenario: app-localization / Target margin warning formats the limit in code
    // spectra-scenario: app-localization / Target margin warning formats the limit in code / Target margin warning text per language
    /// 驗證可用比例用盡的提示依 App 語言呈現百分比與完整句子，百分比由程式格式化後帶入，不寫死在翻譯裡
    ///
    /// - Parameter scenario: 測試語言與預期提示
    @Test("可用比例用盡的提示依語言呈現", arguments: [
        LocalizedMessageCase(
            language: .traditionalChinese,
            expected: "目標毛利加上抽成比例必須低於 100% 才能計算建議售價。"
        ),
        LocalizedMessageCase(
            language: .english,
            expected: "The target margin plus the fees charged on the selling price must be below 100% to calculate a suggested price."
        ),
    ])
    func targetMarginLimitMessage_各語言_顯示相符提示(scenario: LocalizedMessageCase) {
        // Given
        let viewState = QuoteViewState.makeSample()

        // When
        let message = viewState.targetMarginLimitMessage(locale: scenario.language.locale)

        // Then
        #expect(message.key == "quote.calculator.message.availableShareLimitNotice")
        #expect(scenario.language.resolve(message) == scenario.expected)
    }

    /// 驗證預估獲利提示依 App 語言呈現完整句子，獲利金額取整數新台幣、毛利率固定一位小數，兩者由程式格式化後帶入
    ///
    /// - Parameter scenario: 測試語言與預期提示
    @Test("預估獲利的提示依語言呈現", arguments: [
        LocalizedMessageCase(language: .traditionalChinese, expected: "預估獲利 $1,234 · 25.5%"),
        LocalizedMessageCase(language: .english, expected: "Estimated Profit NT$1,234 · 25.5%"),
    ])
    func estimatedProfitMessage_各語言_顯示獲利金額與毛利率(scenario: LocalizedMessageCase) {
        // Given
        let viewState = QuoteViewState.makeSample()
        let profit = QuotePriceResult.Profit(
            amountTWD: 1_234,
            marginPercent: Decimal(literal: "25.5")
        )

        // When
        let message = viewState.estimatedProfitMessage(
            profit: profit,
            locale: scenario.language.locale
        )

        // Then
        #expect(message.key == "quote.calculator.label.estimatedProfit")
        #expect(scenario.language.resolve(message) == scenario.expected)
    }

    /// 驗證獲利或毛利率讀不懂時，該位置顯示破折號
    @Test("獲利讀不懂時顯示破折號")
    func estimatedProfitMessage_數值讀不懂_顯示破折號() {
        // Given
        let viewState = QuoteViewState.makeSample()
        let profit = QuotePriceResult.Profit(amountTWD: nil, marginPercent: nil)
        let language = AppLanguage.traditionalChinese

        // When
        let message = viewState.estimatedProfitMessage(profit: profit, locale: language.locale)

        // Then
        #expect(language.resolve(message) == "預估獲利 — · —")
    }
}

// MARK: - Nested Types

extension QuoteViewStateTests {

    /// 一種匯率不可用的原因與預期的說明
    struct UnavailableScenario: Sendable {

        /// 底層 Service 丟出的錯誤；匯率裡沒有這個幣別時為 `nil`
        let error: APIError?

        /// 說明的字串目錄 key
        let key: String

        /// 正體中文的完整說明
        let expected: String
    }

    /// 刪除一筆費用之後的內容與預期的焦點
    struct FeeDeletionScenario: Sendable {

        /// 刪除後剩下的費用名稱
        let remainingFeeName: String

        /// 預期的焦點
        let expectedFocus: QuoteViewState.FocusedField?
    }

    /// 一個輸入欄與它寫入 12.5 時預期的意圖
    struct ChangeIntentScenario: Sendable {

        /// 寫入新值的輸入欄
        let field: QuoteViewState.FocusedField

        /// 以 `describe` 寫成文字的意圖
        let expected: String
    }

    /// 本地化提示測試使用的語言與預期字串
    struct LocalizedMessageCase: Sendable {

        /// 測試使用的 App 語言
        let language: AppLanguage

        /// 該語言的完整預期提示
        let expected: String
    }
}

// MARK: - Private Method

private extension QuoteViewStateTests {

    /// 建立共用模組的報價頁狀態，沒有指定的欄位是剛打開畫面的韓圓報價
    ///
    /// - Parameters:
    ///   - rateStatus: 匯率能不能使用
    ///   - amounts: 五個數值欄的內容；沒有指定時全部是 0
    ///   - orderSource: 選定的訂單來源
    ///   - paymentMethod: 選定的付款方式
    ///   - fees: 費用清單
    ///   - estimate: 報價的結果
    ///   - presentedPicker: 目前開啟的選擇器
    /// - Returns: 共用模組的報價頁狀態
    func makeState(
        rateStatus: any SharedPresentation.quote.QuoteRateStatus
            = SharedPresentation.quote.QuoteRateStatus.Usable.shared,
        amounts: SharedPresentation.quote.QuoteAmounts? = nil,
        orderSource: String = "",
        paymentMethod: String = "",
        fees: [SharedPresentation.quote.QuoteFee] = [],
        estimate: any SharedPresentation.quote.QuoteEstimate
            = SharedPresentation.quote.QuoteEstimate.RateUnavailable.shared,
        presentedPicker: SharedPresentation.quote.QuotePicker? = nil
    ) -> SharedPresentation.quote.QuoteState {
        let zeroAmounts = SharedPresentation.quote.QuoteAmounts(
            itemPrice: "0",
            foreignDomesticShipping: "0",
            domesticShippingTwd: "0",
            internationalShippingTwd: "0",
            targetMarginPercent: "0"
        )
        return SharedPresentation.quote.QuoteState(
            content: SharedPresentation.quote.QuoteContent(
                rateStatus: rateStatus,
                fromCurrencyCode: "KRW",
                availableCurrencyCodes: ["TWD", "KRW"],
                amounts: amounts ?? zeroAmounts,
                orderSource: orderSource,
                orderSourceOptions: ["蝦皮", "賣貨便"],
                paymentMethod: paymentMethod,
                paymentMethodOptions: orderSource.isEmpty ? [] : ["信用卡"],
                fees: fees,
                feeItemOptions: ["代購費"],
                estimate: estimate,
                presentedPicker: presentedPicker
            )
        )
    }

    /// 建立四個固定區塊接著各筆費用的成本明細
    ///
    /// - Parameter feeAmounts: 各筆費用的金額，名稱依序為費用1、費用2……
    /// - Returns: 依畫面順序的成本明細
    func makeCostLines(feeAmounts: [String]) -> [SharedPresentation.quote.QuoteCostLine] {
        let fixedLines = [
            SharedPresentation.quote.QuoteCostLine(
                id: "itemCost",
                kind: SharedPresentation.quote.QuoteCostKind.ItemCost.shared,
                amountTwd: "1000",
                share: 0.8
            ),
            SharedPresentation.quote.QuoteCostLine(
                id: "domesticShipping",
                kind: SharedPresentation.quote.QuoteCostKind.DomesticShipping.shared,
                amountTwd: "60",
                share: 0.05
            ),
            SharedPresentation.quote.QuoteCostLine(
                id: "internationalShipping",
                kind: SharedPresentation.quote.QuoteCostKind.InternationalShipping.shared,
                amountTwd: "100",
                share: 0.08
            ),
            SharedPresentation.quote.QuoteCostLine(
                id: "foreignDomesticShipping",
                kind: SharedPresentation.quote.QuoteCostKind.ForeignDomesticShipping.shared,
                amountTwd: "5",
                share: 0.01
            ),
        ]
        let feeLines = feeAmounts.enumerated().map { index, amount in
            SharedPresentation.quote.QuoteCostLine(
                id: "fee:費用\(index + 1)",
                kind: SharedPresentation.quote.QuoteCostKind.Fee(name: "費用\(index + 1)"),
                amountTwd: amount,
                share: 0.02
            )
        }
        return fixedLines + feeLines
    }

    /// 取出算得出售價時的結果
    ///
    /// - Parameter viewState: 畫面的值
    /// - Returns: 報價結果；算不出售價時為 `nil`
    func availableResult(of viewState: QuoteViewState) -> QuotePriceResult? {
        guard case .available(let result) = viewState.estimate else {
            return nil
        }
        return result
    }

    /// 把改變數值的意圖寫成可以比對的文字
    ///
    /// - Parameter intent: 要比對的意圖
    /// - Returns: 意圖的種類、欄位或費用名稱與數值；其他意圖一律寫成 `other`
    func describe(_ intent: any SharedPresentation.quote.QuoteIntent) -> String {
        switch intent.sealedType() {
        case .amountChanged(let amount):
            "amount:\(name(of: amount.value.field)):\(amount.value.value)"

        case .feeValueChanged(let fee):
            "fee:\(fee.value.name):\(fee.value.value)"

        default:
            "other"
        }
    }

    /// 數值欄在共用模組的名稱
    ///
    /// - Parameter field: 共用模組的數值欄
    /// - Returns: 數值欄的名稱
    func name(of field: SharedPresentation.quote.QuoteAmountField) -> String {
        switch field {
        case .ITEM_PRICE:
            "ITEM_PRICE"

        case .FOREIGN_DOMESTIC_SHIPPING:
            "FOREIGN_DOMESTIC_SHIPPING"

        case .DOMESTIC_SHIPPING_TWD:
            "DOMESTIC_SHIPPING_TWD"

        case .INTERNATIONAL_SHIPPING_TWD:
            "INTERNATIONAL_SHIPPING_TWD"

        case .TARGET_MARGIN_PERCENT:
            "TARGET_MARGIN_PERCENT"
        }
    }
}
