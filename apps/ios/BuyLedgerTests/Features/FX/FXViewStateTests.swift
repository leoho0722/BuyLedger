//
//  FXViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `FXViewState` 的單元測試，涵蓋共用狀態的對映、焦點規則與在地化文字
@MainActor
struct FXViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "匯率頁", record: { faults.append($0) })
    }

    /// 驗證已經讀到匯率的狀態逐欄對映，金額與匯率由字串轉成 `Decimal`，匯率時間由毫秒轉成 `Date`
    @Test("已經讀到匯率的狀態逐欄對映成畫面值")
    func init_已讀到匯率_欄位逐一對映() {
        // Given
        let state = makeState(
            rateEpochMillis: 1_777_000_000_000,
            rateSource: "Another Provider",
            amount: "150000.5",
            rate: "0.0228",
            convertedTwd: "3420.0114",
            listedRates: [("KRW", "0.0228"), ("CNY", nil)],
            isCurrencyPickerPresented: true
        )

        // When
        let viewState = FXViewState(state, reader: reader)

        // Then
        #expect(
            viewState == FXViewState(
                amount: Decimal(literal: "150000.5"),
                fromCurrencyCode: "KRW",
                rate: Decimal(literal: "0.0228"),
                convertedTWD: Decimal(literal: "3420.0114"),
                isConversionOutOfRange: false,
                isLoading: false,
                loadFailureMessage: nil,
                rateDate: Date(timeIntervalSince1970: 1_777_000_000),
                rateSource: "Another Provider",
                listedRates: [
                    FXRateRow(currencyCode: "KRW", rate: Decimal(literal: "0.0228")),
                    FXRateRow(currencyCode: "CNY", rate: nil),
                ],
                availableCurrencyCodes: ["TWD", "KRW", "CNY"],
                isCurrencyPickerPresented: true
            )
        )
        #expect(viewState.listedRates.map(\.id) == ["KRW", "CNY"])
        #expect(faults.events == [])
    }

    /// 驗證還沒讀到匯率時，匯率、換算金額、時間與來源都沒有值而不是 0，也不算讀不懂或超出範圍
    @Test("還沒讀到匯率時沒有任何匯率數字")
    func init_還沒讀到匯率_沒有匯率與換算金額() {
        // Given
        let state = makeState(isLoading: true, listedRates: [("KRW", nil)])

        // When
        let viewState = FXViewState(state, reader: reader)

        // Then
        #expect(viewState.isLoading)
        #expect(viewState.rate == nil)
        #expect(viewState.convertedTWD == nil)
        #expect(viewState.rateDate == nil)
        #expect(viewState.rateSource == nil)
        #expect(viewState.listedRates.map(\.rate) == [nil])
        #expect(!viewState.isConversionOutOfRange)
        #expect(!viewState.isCurrencyPickerPresented)
        #expect(faults.events == [])
    }

    /// 驗證有匯率卻沒有換算結果時標示為超出範圍，畫面才能說明原因
    @Test("有匯率而沒有換算結果時標示為超出範圍")
    func init_有匯率沒有換算結果_標示超出範圍() {
        // Given
        let state = makeState(rate: "4.75", convertedTwd: nil)

        // When
        let viewState = FXViewState(state, reader: .failingOnUnreadable)

        // Then
        #expect(viewState.isConversionOutOfRange)
        #expect(viewState.rate == Decimal(literal: "4.75"))
        #expect(viewState.convertedTWD == nil)
    }

    // spectra-scenario: content-truthfulness / Exchange rate failure offers retry
    // spectra-scenario: network-error-handling / User-facing text is unaffected by the wrapped error
    /// 驗證每一種讀取失敗都對映成這一頁自己的說明，狀態碼原樣帶入；後端不會回報的類別使用通用說明
    ///
    /// - Parameter scenario: 失敗的類別與預期的文字
    /// - Throws: 沒有失敗說明時由 `#require` 丟出
    @Test("每一種讀取失敗顯示對應的說明", arguments: [
        FailureScenario(
            error: .transport(underlying: TestErrors().makeUnderlyingError(message: "連線失敗")),
            key: "fx.rates.message.networkErrorOccurred",
            expected: "網路連線異常；無法顯示即時匯率，請稍後再試。"
        ),
        FailureScenario(
            error: .http(statusCode: 503),
            key: "fx.rates.message.httpErrorCode",
            expected: "匯率 API 回應 HTTP 503；無法顯示即時匯率。"
        ),
        FailureScenario(
            error: .decoding(underlying: TestErrors().makeUnderlyingError(message: "欄位缺漏")),
            key: "fx.rates.message.exchangerateDataInvalid",
            expected: "匯率資料格式異常；無法顯示即時匯率。"
        ),
        FailureScenario(
            error: .appVerificationFailed(underlying: nil),
            key: "fx.rates.message.appVerificationFailed",
            expected: "無法完成 App 驗證；無法顯示即時匯率，請稍後再試。"
        ),
        FailureScenario(
            error: .permissionDenied,
            key: "fx.rates.message.ratesUnavailable",
            expected: "無法顯示即時匯率，請稍後再試。"
        ),
        FailureScenario(
            error: .invalidKey,
            key: "fx.rates.message.ratesUnavailable",
            expected: "無法顯示即時匯率，請稍後再試。"
        ),
        FailureScenario(
            error: .quotaExceeded,
            key: "fx.rates.message.ratesUnavailable",
            expected: "無法顯示即時匯率，請稍後再試。"
        ),
        FailureScenario(
            error: .apiError(code: "unsupported-code"),
            key: "fx.rates.message.ratesUnavailable",
            expected: "無法顯示即時匯率，請稍後再試。"
        ),
    ])
    func init_讀取匯率失敗_顯示對應說明(scenario: FailureScenario) throws {
        // Given
        let state = makeState(loadFailure: scenario.error.sharedNetworkFailure)

        // When
        let viewState = FXViewState(state, reader: .failingOnUnreadable)

        // Then
        let message = try #require(viewState.loadFailureMessage)
        #expect(message.key == scenario.key)
        #expect(AppLanguage.traditionalChinese.resolve(message) == scenario.expected)
    }

    /// 驗證共用模組無法分類的失敗也有說明，不會停在沒有任何訊息的畫面
    ///
    /// - Throws: 沒有失敗說明時由 `#require` 丟出
    @Test("無法分類的失敗顯示通用說明")
    func init_無法分類的失敗_顯示通用說明() throws {
        // Given
        let state = makeState(loadFailure: SharedCapabilities.NetworkFailure.Unclassified.shared)

        // When
        let viewState = FXViewState(state, reader: .failingOnUnreadable)

        // Then
        let message = try #require(viewState.loadFailureMessage)
        #expect(message.key == "fx.rates.message.ratesUnavailable")
    }

    /// 驗證四種數值格式錯誤時都沒有值而不是 0，每個欄位各記一筆只有欄位名稱的紀錄
    @Test("數值格式錯誤時沒有值，紀錄只寫欄位名稱")
    func init_數值格式錯誤_沒有值並只記欄位名稱() {
        // Given
        let state = makeState(
            amount: "1,5",
            rate: "x7",
            convertedTwd: "9e9",
            listedRates: [("KRW", "0x1")]
        )

        // When
        let viewState = FXViewState(state, reader: reader)

        // Then
        #expect(viewState.amount == nil)
        #expect(viewState.rate == nil)
        #expect(viewState.convertedTWD == nil)
        #expect(viewState.listedRates == [FXRateRow(currencyCode: "KRW", rate: nil)])
        #expect(!viewState.isConversionOutOfRange)
        #expect(
            faults.events == [
                "匯率頁的欄位讀不懂：amount",
                "匯率頁的欄位讀不懂：rate",
                "匯率頁的欄位讀不懂：convertedTwd",
                "匯率頁的欄位讀不懂：listedRates.rate",
            ]
        )
    }

    /// 驗證只有幣別選擇器開啟時算正在呈現，讓其他提示等它關閉
    @Test("幣別選擇器開啟時算正在呈現")
    func isPresentingModal_選擇器開啟與關閉_只有開啟時為是() {
        // Given
        let viewStates = [
            FXViewState(makeState(isCurrencyPickerPresented: true), reader: .failingOnUnreadable),
            .sample,
        ]

        // When
        let results = viewStates.map(\.isPresentingModal)

        // Then
        #expect(results == [true, false])
    }

    /// 驗證金額或匯率改變時焦點不動，沒有聚焦時也不會自己聚焦
    ///
    /// - Parameter focus: 改變之前的焦點
    @Test("內容改變時焦點不動", arguments: [FXViewState.FocusedField.amount, nil])
    func resolvedFocus_內容改變_焦點不動(focus: FXViewState.FocusedField?) {
        // Given
        let previous = FXViewState.sampleWithoutRates(isLoading: true)
        let current = FXViewState.sample

        // When
        let resolved = current.resolvedFocus(from: previous, current: focus)

        // Then
        #expect(resolved == focus)
    }

    /// 驗證開啟幣別選擇器時收起鍵盤
    @Test("開啟幣別選擇器時收起鍵盤")
    func resolvedFocus_開啟選擇器_清除焦點() {
        // Given
        let previous = FXViewState(makeState(), reader: .failingOnUnreadable)
        let current = FXViewState(
            makeState(isCurrencyPickerPresented: true),
            reader: .failingOnUnreadable
        )

        // When
        let resolved = current.resolvedFocus(from: previous, current: .amount)

        // Then
        #expect(resolved == nil)
    }

    /// 驗證金額讀不懂、輸入欄消失時收起鍵盤
    @Test("金額欄消失時收起鍵盤")
    func resolvedFocus_金額讀不懂_清除焦點() {
        // Given
        let previous = FXViewState(makeState(), reader: .failingOnUnreadable)
        let current = FXViewState(makeState(amount: "1,5"), reader: reader)

        // When
        let resolved = current.resolvedFocus(from: previous, current: .amount)

        // Then
        #expect(resolved == nil)
    }

    /// 驗證英文與正體中文都顯示來源幣別與四位小數匯率
    ///
    /// - Parameter language: 解析換算說明的 App 語言
    @Test(
        "換算說明顯示來源幣別與四位小數匯率",
        arguments: [AppLanguage.english, .traditionalChinese]
    )
    func conversionLabel_有匯率_顯示來源幣別與四位小數匯率(language: AppLanguage) {
        // Given
        let viewState = FXViewState(
            makeState(rate: "0.024", convertedTwd: "3600"),
            reader: .failingOnUnreadable
        )

        // When
        let label = viewState.conversionLabel(locale: language.locale)

        // Then
        #expect(label.key == "fx.rates.label.conversionRate")
        #expect(language.resolve(label) == "1 KRW = 0.0240 TWD")
    }

    /// 驗證沒有匯率時在匯率位置顯示破折號
    ///
    /// - Parameter language: 解析換算說明的 App 語言
    @Test(
        "沒有匯率時換算說明顯示破折號",
        arguments: [AppLanguage.english, .traditionalChinese]
    )
    func conversionLabel_無匯率_匯率位置顯示破折號(language: AppLanguage) {
        // Given
        let viewState = FXViewState(makeState(), reader: .failingOnUnreadable)

        // When
        let label = viewState.conversionLabel(locale: language.locale)

        // Then
        #expect(label.key == "fx.rates.label.conversionRate")
        #expect(language.resolve(label) == "1 KRW = — TWD")
    }

    /// 驗證尚未取得匯率時依英文與正體中文顯示尚未連線
    ///
    /// - Parameter scenario: 解析語言與完整預期文字
    @Test("還沒有匯率時副標顯示尚未連線", arguments: [
        SubtitleScenario(language: .traditionalChinese, expected: "尚未連線"),
        SubtitleScenario(language: .english, expected: "Not connected"),
    ])
    func rateSourceSubtitle_沒有匯率_顯示尚未連線(scenario: SubtitleScenario) {
        // Given
        let viewState = FXViewState(makeState(), reader: .failingOnUnreadable)

        // When
        let subtitle = viewState.rateSourceSubtitle(
            timeZone: .gmt,
            locale: scenario.language.locale
        )

        // Then
        #expect(subtitle.key == "fx.rates.label.notConnected")
        #expect(scenario.language.resolve(subtitle) == scenario.expected)
    }

    // spectra-scenario: backend-client-access / The backend has moved to another provider
    // spectra-scenario: backend-client-access / The response names no provider
    // spectra-scenario: backend-client-access / The provider has not published new rates
    /// 驗證副標與橫幅顯示回應提供的來源與匯率的時間，沒有來源時只有時間
    ///
    /// - Parameter scenario: 解析語言、來源與兩處的完整預期文字
    /// - Throws: 橫幅沒有說明時由 `#require` 丟出
    @Test("有匯率時顯示來源與時間，沒有來源時只顯示時間", arguments: [
        RateOriginScenario(
            language: .traditionalChinese,
            source: "Another Provider",
            expectedSubtitle: "Another Provider · 4/24 03:06",
            expectedStatus: "匯率來自 Another Provider · 4/24 03:06"
        ),
        RateOriginScenario(
            language: .english,
            source: "Another Provider",
            expectedSubtitle: "Another Provider · 4/24 03:06",
            expectedStatus: "Rates from Another Provider · 4/24 03:06"
        ),
        RateOriginScenario(
            language: .traditionalChinese,
            source: nil,
            expectedSubtitle: "4/24 03:06",
            expectedStatus: "匯率更新於 4/24 03:06"
        ),
        RateOriginScenario(
            language: .english,
            source: nil,
            expectedSubtitle: "4/24 03:06",
            expectedStatus: "Rates updated 4/24 03:06"
        ),
    ])
    func rateSourceSubtitle_有匯率_顯示來源與匯率時間(scenario: RateOriginScenario) throws {
        // Given
        let viewState = FXViewState(
            makeState(rateEpochMillis: 1_777_000_000_000, rateSource: scenario.source),
            reader: .failingOnUnreadable
        )
        let locale = scenario.language.locale

        // When
        let subtitle = viewState.rateSourceSubtitle(timeZone: .gmt, locale: locale)
        let status = viewState.rateStatusMessage(timeZone: .gmt, locale: locale)

        // Then
        #expect(scenario.language.resolve(subtitle) == scenario.expectedSubtitle)
        #expect(scenario.language.resolve(try #require(status)) == scenario.expectedStatus)
    }

    /// 驗證還沒讀到匯率時橫幅沒有說明，不會顯示成已經有匯率
    @Test("還沒有匯率時橫幅沒有說明")
    func rateStatusMessage_沒有匯率_沒有說明() {
        // Given
        let viewState = FXViewState(makeState(), reader: .failingOnUnreadable)

        // When
        let status = viewState.rateStatusMessage(
            timeZone: .gmt,
            locale: AppLanguage.traditionalChinese.locale
        )

        // Then
        #expect(status == nil)
    }
}

// MARK: - Nested Types

extension FXViewStateTests {

    /// 一種讀取失敗與預期的說明
    struct FailureScenario: Sendable {

        /// 底層 Service 丟出的錯誤
        let error: APIError

        /// 說明的字串目錄 key
        let key: String

        /// 正體中文的完整說明
        let expected: String
    }

    /// 匯率的來源與兩處說明的字面值預期
    struct RateOriginScenario: Sendable {

        /// 解析說明的 App 語言
        let language: AppLanguage

        /// 匯率供應商的顯示名稱；後端沒有提供時為 `nil`
        let source: String?

        /// 即時匯率列副標的完整預期文字
        let expectedSubtitle: String

        /// 狀態橫幅的完整預期文字
        let expectedStatus: String
    }

    /// 匯率副標的解析語言與字面值預期
    struct SubtitleScenario: Sendable {

        /// 解析副標的 App 語言
        let language: AppLanguage

        /// 該語言下的完整預期文字
        let expected: String
    }
}

// MARK: - Private Method

private extension FXViewStateTests {

    /// 建立共用模組的匯率頁狀態，沒有指定的欄位是還沒讀到匯率的韓圓
    ///
    /// - Parameters:
    ///   - isLoading: 是否正在讀取匯率
    ///   - loadFailure: 讀取失敗的類別
    ///   - rateEpochMillis: 匯率時間的毫秒
    ///   - rateSource: 匯率供應商的顯示名稱
    ///   - amount: 輸入的金額
    ///   - rate: 1 韓圓換得的新台幣
    ///   - convertedTwd: 換算後的新台幣金額
    ///   - listedRates: 匯率清單的幣別與匯率
    ///   - isCurrencyPickerPresented: 是否開啟來源幣別的選擇器
    /// - Returns: 共用模組的匯率頁狀態
    func makeState(
        isLoading: Bool = false,
        loadFailure: (any SharedCapabilities.NetworkFailure)? = nil,
        rateEpochMillis: Int64? = nil,
        rateSource: String? = nil,
        amount: String = "150000",
        rate: String? = nil,
        convertedTwd: String? = nil,
        listedRates: [(currencyCode: String, rate: String?)] = [],
        isCurrencyPickerPresented: Bool = false
    ) -> SharedPresentation.fx.FXState {
        SharedPresentation.fx.FXState(
            content: SharedPresentation.fx.FXContent(
                isLoading: isLoading,
                loadFailure: loadFailure,
                rateEpochMillis: rateEpochMillis,
                rateSource: rateSource,
                fromCurrencyCode: "KRW",
                amount: amount,
                rate: rate,
                convertedTwd: convertedTwd,
                listedRates: listedRates.map {
                    SharedPresentation.fx.FXListedRate(currencyCode: $0.currencyCode, rate: $0.rate)
                },
                availableCurrencyCodes: ["TWD", "KRW", "CNY"],
                isCurrencyPickerPresented: isCurrencyPickerPresented
            )
        )
    }
}
