//
//  QuoteViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import Foundation

/// 報價試算顯示的值，由共用模組的報價頁狀態對映
///
/// - Note: 五個數值欄讀不懂時為 `nil`，不提供編輯
struct QuoteViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 來源幣別下的商品本金
    let itemPrice: Decimal?

    /// 來源幣別下的來源國當地運費
    let foreignDomesticShipping: Decimal?

    /// 國內運費 (TWD)
    let domesticShippingTWD: Decimal?

    /// 國際運費 (TWD)
    let internationalShippingTWD: Decimal?

    /// 目標毛利百分比，30 代表 30%
    let targetMarginPercent: Decimal?

    /// 來源幣別的匯率能不能使用
    let rateStatus: RateStatus

    /// 來源幣別代碼
    let fromCurrencyCode: String

    /// 可以選為來源的幣別代碼，依選單顯示的順序
    let availableCurrencyCodes: [String]

    /// 選定的訂單來源名稱；空字串代表尚未選擇
    let orderSource: String

    /// 可以選的訂單來源名稱，順序和主檔相同
    let orderSourceOptions: [String]

    /// 選定的付款方式名稱；空字串代表尚未選擇
    let paymentMethod: String

    /// 目前訂單來源接受的付款方式名稱
    let paymentMethodOptions: [String]

    /// 付款方式是否可以選擇；要先選訂單來源
    let isPaymentMethodSelectable: Bool

    /// 目前套用的費用清單
    let fees: [QuoteFeeItem]

    /// 還沒加入費用清單的費用項目名稱
    let feeItemOptions: [String]

    /// 報價的結果
    let estimate: Estimate

    /// 目前開啟的選擇器，一次只有一個；沒有時為 `nil`
    let presentedPicker: Picker?
}

// MARK: - Init

extension QuoteViewState {

    /// 由共用模組的報價頁狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的報價頁狀態
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ state: SharedPresentation.quote.QuoteState, reader: SharedFieldReader) {
        let content = state.content
        let amounts = content.amounts
        self.init(
            itemPrice: reader.decimal(amounts.itemPrice, field: "itemPrice"),
            foreignDomesticShipping: reader.decimal(
                amounts.foreignDomesticShipping,
                field: "foreignDomesticShipping"
            ),
            domesticShippingTWD: reader.decimal(
                amounts.domesticShippingTwd,
                field: "domesticShippingTwd"
            ),
            internationalShippingTWD: reader.decimal(
                amounts.internationalShippingTwd,
                field: "internationalShippingTwd"
            ),
            targetMarginPercent: reader.decimal(
                amounts.targetMarginPercent,
                field: "targetMarginPercent"
            ),
            rateStatus: RateStatus(content.rateStatus),
            fromCurrencyCode: content.fromCurrencyCode,
            availableCurrencyCodes: content.availableCurrencyCodes,
            orderSource: content.orderSource,
            orderSourceOptions: content.orderSourceOptions,
            paymentMethod: content.paymentMethod,
            paymentMethodOptions: content.paymentMethodOptions,
            isPaymentMethodSelectable: content.isPaymentMethodSelectable,
            fees: content.fees.map { QuoteFeeItem($0, reader: reader) },
            feeItemOptions: content.feeItemOptions,
            estimate: Estimate(content.estimate, reader: reader),
            presentedPicker: content.presentedPicker.map { Picker($0) }
        )
    }
}

// MARK: - Nested Types

extension QuoteViewState {

    /// 來源幣別的匯率能不能使用
    enum RateStatus: Equatable, Sendable {

        /// 正在讀取匯率
        case loading

        /// 可以換算
        case usable

        /// 不能換算
        ///
        /// - Parameter reason: 顯示給使用者的原因
        case unavailable(reason: LocalizedStringResource)
    }

    /// 報價的結果
    enum Estimate: Equatable, Sendable {

        /// 沒有可用的匯率
        case rateUnavailable

        /// 目標毛利加上以收款計算的費率達到 100%，算不出售價
        case shareUnavailable

        /// 金額超過能表示的位數
        case outOfRange

        /// 算出建議售價
        ///
        /// - Parameter result: 建議售價、獲利與成本明細
        case available(QuotePriceResult)
    }

    /// 報價頁的選擇器
    enum Picker: Equatable, Sendable {

        /// 來源幣別
        case currency

        /// 訂單來源
        case orderSource

        /// 付款方式
        case paymentMethod

        /// 要加入的費用項目
        case feeItem
    }

    /// 報價輸入欄的焦點識別值，依畫面由上而下排列
    enum FocusedField: Hashable, Sendable {

        /// 商品本金
        case itemPrice

        /// 來源國當地運費
        case foreignDomesticShipping

        /// 國內運費
        case domesticShippingTWD

        /// 國際運費
        case internationalShippingTWD

        /// 目標毛利率
        case targetMarginPercent

        /// 費用清單內某筆費用的數值，以費用名稱定位
        ///
        /// - Parameter name: 費用名稱
        case feeValue(name: String)
    }
}

private extension QuoteViewState.RateStatus {

    /// 由共用模組的匯率狀態建立
    ///
    /// - Parameter status: 共用模組的匯率狀態
    init(_ status: any SharedPresentation.quote.QuoteRateStatus) {
        switch status.sealedType() {
        case .loading:
            self = .loading

        case .usable:
            self = .usable

        case .unavailable(let unavailable):
            self = .unavailable(reason: Self.reason(for: unavailable.value.failure))
        }
    }

    /// 把讀取匯率失敗的類別轉成顯示給使用者的原因
    ///
    /// - Parameter failure: 讀取匯率失敗的類別；讀到的匯率裡沒有這個幣別時為 `nil`
    /// - Returns: 依 App 語言顯示給使用者的原因
    static func reason(
        for failure: (any SharedCapabilities.NetworkFailure)?
    ) -> LocalizedStringResource {
        guard let failure else {
            return "quote.calculator.message.exchangeRateAvailable"
        }
        switch failure.sealedType() {
        case .invalidKey:
            return "quote.calculator.message.exchangeRateApiKeyMissing"

        case .quotaExceeded:
            return "quote.calculator.message.monthsExchangerateApi"

        case .transport:
            return "quote.calculator.message.networkErrorOccurred"

        case .http(let http):
            // 字串目錄的參數是 `Int`，共用模組交出的是 `Int32`
            let statusCode = Int(http.value.statusCode)
            return LocalizedStringResource(
                "quote.calculator.message.httpErrorCode",
                defaultValue: "\(statusCode)"
            )

        case .decoding:
            return "quote.calculator.message.exchangerateDataInvalid"

        case .api(let api):
            let code = api.value.code
            return LocalizedStringResource(
                "quote.calculator.message.apiErrorCode",
                defaultValue: "\(code)"
            )

        case .appVerificationFailed:
            return "quote.calculator.message.appVerificationFailed"

        case .permissionDenied, .unclassified:
            return "quote.calculator.message.suggestedPriceUnavailable"
        }
    }
}

private extension QuoteViewState.Estimate {

    /// 由共用模組的報價結果建立
    ///
    /// - Parameters:
    ///   - estimate: 共用模組的報價結果
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ estimate: any SharedPresentation.quote.QuoteEstimate, reader: SharedFieldReader) {
        switch estimate.sealedType() {
        case .rateUnavailable:
            self = .rateUnavailable

        case .shareUnavailable:
            self = .shareUnavailable

        case .outOfRange:
            self = .outOfRange

        case .available(let available):
            self = .available(QuotePriceResult(available.value, reader: reader))
        }
    }
}

private extension QuoteViewState.Picker {

    /// 由共用模組的選擇器建立
    ///
    /// - Parameter picker: 共用模組的選擇器
    init(_ picker: SharedPresentation.quote.QuotePicker) {
        switch picker {
        case .CURRENCY:
            self = .currency

        case .ORDER_SOURCE:
            self = .orderSource

        case .PAYMENT_METHOD:
            self = .paymentMethod

        case .FEE_ITEM:
            self = .feeItem
        }
    }
}

// MARK: - Computed Properties

extension QuoteViewState {

    /// 是否正在讀取匯率
    var isLoadingRates: Bool {
        rateStatus == .loading
    }

    /// 匯率不可用時顯示的原因；讀取中或匯率可用時為 `nil`
    var rateUnavailableReason: LocalizedStringResource? {
        guard case .unavailable(let reason) = rateStatus else {
            return nil
        }
        return reason
    }

    /// 是否還有比例留給成本；沒有時算不出建議售價
    var hasAvailableShare: Bool {
        estimate != .shareUnavailable
    }

    /// 建議售價；算不出來時為 `nil`
    var suggestedTWD: Decimal? {
        guard case .available(let result) = estimate else {
            return nil
        }
        return result.suggestedTWD
    }

    /// 任一個選擇器正在呈現
    var isPresentingModal: Bool {
        presentedPicker != nil
    }

    #if DEBUG

    /// Preview 使用的固定內容，選了訂單來源與付款方式並帶入兩筆費用
    static var sample: QuoteViewState {
        makeSample(
            itemPrice: 1_000,
            domesticShippingTWD: 60,
            targetMarginPercent: 30,
            fromCurrencyCode: "TWD",
            orderSource: "蝦皮",
            paymentMethod: "信用卡",
            fees: [
                QuoteFeeItem(
                    name: "金流手續費",
                    calculation: .rate,
                    value: Decimal(sign: .plus, exponent: -2, significand: 275)
                ),
                QuoteFeeItem(name: "包材費", calculation: .fixedAmount, value: 30),
            ],
            estimate: .available(.sample)
        )
    }

    #endif
}

// MARK: - Internal Method

extension QuoteViewState {

    /// 聚焦的數值欄消失或任何選擇器開啟時收起鍵盤，其他改變不影響焦點
    ///
    /// - Parameters:
    ///   - previous: 改變之前的畫面值
    ///   - current: 目前聚焦的輸入欄
    /// - Returns: 應該聚焦的輸入欄，`nil` 時收起鍵盤
    func resolvedFocus(from previous: Self, current: FocusedField?) -> FocusedField? {
        guard let current, value(of: current) != nil, presentedPicker == nil else {
            return nil
        }
        return current
    }

    /// 查詢一個數值欄目前的值
    ///
    /// - Parameter field: 要查詢的數值欄
    /// - Returns: 欄位的值；讀不懂，或費用已經不在清單時為 `nil`
    func value(of field: FocusedField) -> Decimal? {
        switch field {
        case .itemPrice:
            itemPrice

        case .foreignDomesticShipping:
            foreignDomesticShipping

        case .domesticShippingTWD:
            domesticShippingTWD

        case .internationalShippingTWD:
            internationalShippingTWD

        case .targetMarginPercent:
            targetMarginPercent

        case .feeValue(let name):
            fees.first { $0.name == name }?.value
        }
    }

    /// 依 App 語言組出可用比例用盡的提示：目標毛利加上以售價收取的費用必須低於 100%
    ///
    /// - Parameter locale: 用於格式化百分比與解析提示的地區設定
    /// - Returns: 含比例上限的本地化提示
    func targetMarginLimitMessage(locale: Locale) -> LocalizedStringResource {
        let limit = 1.0.formatted(.percentUpToOneFractionDigit(locale: locale))
        return LocalizedStringResource(
            "quote.calculator.message.availableShareLimitNotice",
            defaultValue: "\(limit)"
        )
    }

    /// 依 App 語言組出預估獲利與預估毛利率的提示
    ///
    /// - Parameters:
    ///   - profit: 以建議售價收款時的獲利
    ///   - locale: 用於格式化金額與百分比、解析提示的地區設定
    /// - Returns: 含預估獲利金額與預估毛利率的本地化提示
    func estimatedProfitMessage(
        profit: QuotePriceResult.Profit,
        locale: Locale
    ) -> LocalizedStringResource {
        let marginFormat: Decimal.FormatStyle.Percent = .percent
            .precision(.fractionLength(1))
            .locale(locale)
        let amount = OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(profit.amountTWD)
        let margin = OptionalPlaceholderFormatStyle(marginFormat)
            .format(profit.marginPercent.map { $0 / 100 })
        return LocalizedStringResource(
            "quote.calculator.label.estimatedProfit",
            defaultValue: "\(amount)\(margin)"
        )
    }

    #if DEBUG

    /// 建立 Preview 與畫面快照使用的固定內容，沒有指定的欄位和剛打開畫面時相同
    ///
    /// - Parameters:
    ///   - itemPrice: 來源幣別下的商品本金
    ///   - foreignDomesticShipping: 來源幣別下的來源國當地運費
    ///   - domesticShippingTWD: 國內運費 (TWD)
    ///   - internationalShippingTWD: 國際運費 (TWD)
    ///   - targetMarginPercent: 目標毛利百分比
    ///   - rateStatus: 匯率能不能使用
    ///   - fromCurrencyCode: 來源幣別代碼
    ///   - orderSource: 訂單來源名稱，空字串代表尚未選擇
    ///   - paymentMethod: 付款方式名稱，空字串代表尚未選擇
    ///   - fees: 費用清單
    ///   - estimate: 報價的結果
    ///   - presentedPicker: 目前開啟的選擇器
    /// - Returns: 固定內容
    static func makeSample(
        itemPrice: Decimal? = 0,
        foreignDomesticShipping: Decimal? = 0,
        domesticShippingTWD: Decimal? = 0,
        internationalShippingTWD: Decimal? = 0,
        targetMarginPercent: Decimal? = 0,
        rateStatus: RateStatus = .usable,
        fromCurrencyCode: String = "KRW",
        orderSource: String = "",
        paymentMethod: String = "",
        fees: [QuoteFeeItem] = [],
        estimate: Estimate = .rateUnavailable,
        presentedPicker: Picker? = nil
    ) -> QuoteViewState {
        QuoteViewState(
            itemPrice: itemPrice,
            foreignDomesticShipping: foreignDomesticShipping,
            domesticShippingTWD: domesticShippingTWD,
            internationalShippingTWD: internationalShippingTWD,
            targetMarginPercent: targetMarginPercent,
            rateStatus: rateStatus,
            fromCurrencyCode: fromCurrencyCode,
            availableCurrencyCodes: ["TWD", "KRW", "JPY", "USD", "CNY"],
            orderSource: orderSource,
            orderSourceOptions: ["蝦皮", "賣貨便"],
            paymentMethod: paymentMethod,
            paymentMethodOptions: orderSource.isEmpty ? [] : ["信用卡", "轉帳"],
            isPaymentMethodSelectable: !orderSource.isEmpty,
            fees: fees,
            feeItemOptions: ["代購費"],
            estimate: estimate,
            presentedPicker: presentedPicker
        )
    }

    #endif
}

extension QuoteViewState.FocusedField {

    /// 建立這個數值欄寫入新值時要送出的意圖
    ///
    /// - Parameter value: 使用者輸入的值
    /// - Returns: 帶有正規化十進位字串的意圖
    func changeIntent(value: Decimal) -> any SharedPresentation.quote.QuoteIntent {
        let text = CanonicalDecimal(value).text
        switch self {
        case .itemPrice:
            return SharedPresentation.quote.QuoteIntent.AmountChanged(
                field: .ITEM_PRICE,
                value: text
            )

        case .foreignDomesticShipping:
            return SharedPresentation.quote.QuoteIntent.AmountChanged(
                field: .FOREIGN_DOMESTIC_SHIPPING,
                value: text
            )

        case .domesticShippingTWD:
            return SharedPresentation.quote.QuoteIntent.AmountChanged(
                field: .DOMESTIC_SHIPPING_TWD,
                value: text
            )

        case .internationalShippingTWD:
            return SharedPresentation.quote.QuoteIntent.AmountChanged(
                field: .INTERNATIONAL_SHIPPING_TWD,
                value: text
            )

        case .targetMarginPercent:
            return SharedPresentation.quote.QuoteIntent.AmountChanged(
                field: .TARGET_MARGIN_PERCENT,
                value: text
            )

        case .feeValue(let name):
            return SharedPresentation.quote.QuoteIntent.FeeValueChanged(name: name, value: text)
        }
    }
}
