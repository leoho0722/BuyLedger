//
//  FxViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Foundation

/// 匯率工具顯示的值，由共用模組的匯率頁狀態對映
struct FxViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 輸入的金額，單位是來源幣別；讀不懂時為 `nil`，不提供編輯
    let amount: Decimal?

    /// 來源幣別代碼
    let fromCurrencyCode: String

    /// 1 單位來源幣別換得的新台幣；沒有匯率時為 `nil`
    let rate: Decimal?

    /// 換算後的新台幣金額；沒有匯率或算不出來時為 `nil`
    let convertedTWD: Decimal?

    /// 有匯率，但換算結果超過能表示的位數
    let isConversionOutOfRange: Bool

    /// 是否正在讀取匯率；重新讀取時仍顯示上一次的匯率
    let isLoading: Bool

    /// 最近一次讀取匯率失敗時顯示的訊息；沒有失敗時為 `nil`
    let loadFailureMessage: LocalizedStringResource?

    /// 目前匯率的時間；還沒讀到匯率時為 `nil`
    let rateDate: Date?

    /// 目前匯率的供應商名稱；還沒讀到匯率，或後端沒有提供時為 `nil`
    let rateSource: String?

    /// 匯率列表的各列，不含新台幣
    let listedRates: [FxRateRow]

    /// 可以選為來源的幣別代碼，依選單顯示的順序
    let availableCurrencyCodes: [String]

    /// 幣別選擇器是否開啟
    let isCurrencyPickerPresented: Bool
}

// MARK: - Init

extension FxViewState {

    /// 由共用模組的匯率頁狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的匯率頁狀態
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ state: SharedPresentation.fx.FxState, reader: SharedFieldReader) {
        let content = state.content
        self.init(
            amount: reader.decimal(content.amount, field: "amount"),
            fromCurrencyCode: content.fromCurrencyCode,
            rate: reader.decimal(content.rate, field: "rate"),
            convertedTWD: reader.decimal(content.convertedTwd, field: "convertedTwd"),
            isConversionOutOfRange: content.rate != nil && content.convertedTwd == nil,
            isLoading: content.isLoading,
            loadFailureMessage: content.loadFailure.map { Self.message(for: $0) },
            rateDate: content.rateEpochMillis.map { EpochMilliseconds($0).date },
            rateSource: content.rateSource,
            listedRates: content.listedRates.map {
                FxRateRow(
                    currencyCode: $0.currencyCode,
                    rate: reader.decimal($0.rate, field: "listedRates.rate")
                )
            },
            availableCurrencyCodes: content.availableCurrencyCodes,
            isCurrencyPickerPresented: content.presentedPicker == .CURRENCY
        )
    }
}

// MARK: - Nested Types

extension FxViewState {

    /// 匯率工具的輸入欄
    enum FocusedField: Hashable, Sendable {

        /// 來源幣別的金額
        case amount
    }
}

// MARK: - Computed Properties

extension FxViewState {

    /// 幣別選擇器正在呈現
    var isPresentingModal: Bool {
        isCurrencyPickerPresented
    }

    #if DEBUG

    /// Preview 使用的固定內容，已經讀到匯率
    static var sample: FxViewState {
        FxViewState(
            amount: 150_000,
            fromCurrencyCode: "KRW",
            rate: Decimal(sign: .plus, exponent: -4, significand: 228),
            convertedTWD: 3_420,
            isConversionOutOfRange: false,
            isLoading: false,
            loadFailureMessage: nil,
            rateDate: Date(timeIntervalSince1970: 1_777_000_000),
            rateSource: "Example Rates",
            listedRates: [
                FxRateRow(
                    currencyCode: "KRW",
                    rate: Decimal(sign: .plus, exponent: -4, significand: 228)
                ),
                FxRateRow(
                    currencyCode: "JPY",
                    rate: Decimal(sign: .plus, exponent: -4, significand: 2_105)
                ),
                FxRateRow(currencyCode: "CNY", rate: nil),
            ],
            availableCurrencyCodes: ["TWD", "KRW", "JPY", "CNY"],
            isCurrencyPickerPresented: false
        )
    }

    #endif
}

// MARK: - Internal Method

extension FxViewState {

    /// 金額欄消失或幣別選擇器開啟時收起鍵盤，其他改變不影響焦點
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄，`nil` 時收起鍵盤
    func resolvedFocus(from previous: Self, current: FocusedField?) -> FocusedField? {
        guard amount != nil, !isCurrencyPickerPresented else {
            return nil
        }
        return current
    }

    /// 組出換算說明，依 App 語言呈現一單位目前來源幣別等於多少 TWD
    ///
    /// - Parameter locale: App 選定、用於呈現的 `locale`
    /// - Returns: 換算說明的本地化文字，無匯率時匯率位置為破折號
    func conversionLabel(locale: Locale) -> LocalizedStringResource {
        let rateFormat: Decimal.FormatStyle = .number
            .precision(.fractionLength(4))
            .locale(locale)
        let rateText = OptionalPlaceholderFormatStyle(rateFormat).format(rate)

        return LocalizedStringResource(
            "fx.rates.label.conversionRate",
            defaultValue: "\(fromCurrencyCode)\(rateText)"
        )
    }

    /// 組出狀態橫幅的說明，有來源時顯示來源與匯率時間，沒有時只顯示匯率時間
    ///
    /// - Parameters:
    ///   - timeZone: 判定匯率時間所屬月日與時分的時區
    ///   - locale: App 選定、用於呈現的 `locale`
    /// - Returns: 橫幅的本地化文字；還沒讀到匯率時為 `nil`
    func rateStatusMessage(timeZone: TimeZone, locale: Locale) -> LocalizedStringResource? {
        guard let rateDate else {
            return nil
        }

        let timestamp = rateDate.formatted(.monthDayTime(timeZone: timeZone, locale: locale))
        guard let rateSource else {
            return LocalizedStringResource(
                "fx.rates.message.updatedTimestamp",
                defaultValue: "\(timestamp)"
            )
        }
        return LocalizedStringResource(
            "fx.rates.message.sourceTimestamp",
            defaultValue: "\(rateSource)\(timestamp)"
        )
    }

    /// 組出即時匯率列的副標，還沒讀到匯率時顯示尚未連線，沒有來源時只顯示匯率時間
    ///
    /// - Parameters:
    ///   - timeZone: 判定匯率時間所屬月日與時分的時區
    ///   - locale: App 選定、用於呈現的 `locale`
    /// - Returns: 尚未連線、來源與匯率時間，或只有匯率時間的本地化文字
    func rateSourceSubtitle(timeZone: TimeZone, locale: Locale) -> LocalizedStringResource {
        guard let rateDate else {
            return "fx.rates.label.connected"
        }

        let timestamp = rateDate.formatted(.monthDayTime(timeZone: timeZone, locale: locale))
        guard let rateSource else {
            return LocalizedStringResource(
                "fx.rates.label.timestamp",
                defaultValue: "\(timestamp)"
            )
        }
        return LocalizedStringResource(
            "fx.rates.label.sourceTimestamp",
            defaultValue: "\(rateSource)\(timestamp)"
        )
    }

    #if DEBUG

    /// Preview 使用的固定內容，還沒有匯率
    ///
    /// - Parameters:
    ///   - isLoading: 是否正在讀取匯率
    ///   - loadFailureMessage: 讀取失敗時顯示的訊息
    /// - Returns: 沒有任何匯率的內容
    static func sampleWithoutRates(
        isLoading: Bool = false,
        loadFailureMessage: LocalizedStringResource? = nil
    ) -> FxViewState {
        FxViewState(
            amount: 150_000,
            fromCurrencyCode: "KRW",
            rate: nil,
            convertedTWD: nil,
            isConversionOutOfRange: false,
            isLoading: isLoading,
            loadFailureMessage: loadFailureMessage,
            rateDate: nil,
            rateSource: nil,
            listedRates: [
                FxRateRow(currencyCode: "KRW", rate: nil),
                FxRateRow(currencyCode: "JPY", rate: nil),
            ],
            availableCurrencyCodes: ["TWD", "KRW", "JPY"],
            isCurrencyPickerPresented: false
        )
    }

    #endif
}

// MARK: - Private Method

private extension FxViewState {

    /// 把讀取匯率失敗的類別轉成顯示給使用者的訊息
    ///
    /// - Parameter failure: 讀取匯率失敗的類別
    /// - Returns: 依 App 語言顯示給使用者的錯誤訊息
    static func message(
        for failure: any SharedCapabilities.NetworkFailure
    ) -> LocalizedStringResource {
        switch failure.sealedType() {
        case .transport:
            return "fx.rates.message.networkErrorOccurred"

        case .http(let http):
            // 字串目錄的參數是 `Int`，共用模組交出的是 `Int32`
            let statusCode = Int(http.value.statusCode)
            return LocalizedStringResource(
                "fx.rates.message.httpErrorCode",
                defaultValue: "\(statusCode)"
            )

        case .decoding:
            return "fx.rates.message.exchangerateDataInvalid"

        case .appVerificationFailed:
            return "fx.rates.message.appVerificationFailed"

        // 前四種只有 AI 供應商會回報，匯率不會產生
        case .invalidKey, .permissionDenied, .quotaExceeded, .api, .unclassified:
            return "fx.rates.message.ratesUnavailable"
        }
    }
}
