package com.leoho.buyledger.shared.presentation.quote

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.currency.FakeCurrencyCatalogProvider
import com.leoho.buyledger.shared.presentation.fx.FakeExchangeRateProvider
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.test.TestResult

// 報價頁的測試共用的輸入、費用與執行方式

/** 報價頁的 Store 測試工具 */
internal typealias QuoteTester = StoreTester<QuoteState, QuoteIntent, QuoteOutput>

/** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
internal val quoteCollator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

/**
 * 以窮舉的方式測試報價頁的 reducer，從指定的輸入開始
 *
 * @param draft 開始時的輸入
 * @param lookups 主檔的查詢
 * @param exchangeRates 匯率的來源
 * @param currencyCatalog 快取的幣別清單
 * @param runningEffects 測試結束時預期還在執行的副作用
 * @param body 送出意圖並說明結果
 * @return 測試的結果
 */
internal fun testQuote(
    draft: QuoteDraft = QuoteDraft(),
    lookups: LedgerQuerySource<LookupCatalogReadResult> = FakeLedgerQuerySource(),
    exchangeRates: ExchangeRateProvider = FakeExchangeRateProvider(),
    currencyCatalog: CurrencyCatalogProvider = FakeCurrencyCatalogProvider(),
    runningEffects: Set<EffectKey> = emptySet(),
    body: suspend QuoteTester.() -> Unit,
): TestResult = testStore(
    makeReducer = {
        StartingReducer(QuoteReducer(lookups, exchangeRates, currencyCatalog, quoteCollator), draft)
    },
    runningEffects = runningEffects,
    body = body,
)

/**
 * 從指定的輸入開始的報價 reducer，其他行為和 [base] 相同
 *
 * @property base 受測的 reducer
 * @property draft 開始時的輸入
 */
private class StartingReducer(
    private val base: QuoteReducer,
    private val draft: QuoteDraft,
) : Reducer<QuoteState, QuoteIntent, QuoteOutput> by base {

    /**
     * 由 [draft] 算出的狀態
     *
     * @return 開始時的狀態
     */
    override fun initialState(): QuoteState = draft.toState(quoteCollator)
}

/**
 * 送出意圖並說明輸入的變化
 *
 * @param intent 要送出的意圖
 * @param change 由目前的輸入算出預期的輸入；不傳代表不變
 * @return 處理後的畫面內容
 */
internal fun QuoteTester.update(
    intent: QuoteIntent,
    change: QuoteDraft.() -> QuoteDraft = { this },
): QuoteContent {
    lateinit var content: QuoteContent
    send(intent) { draft.change().toState(quoteCollator).also { content = it.content } }
    return content
}

/**
 * 說明副作用回報的意圖與輸入的變化
 *
 * @param intent 預期回報的意圖
 * @param change 由目前的輸入算出預期的輸入；不傳代表不變
 * @return 處理後的畫面內容
 */
internal fun QuoteTester.receiveUpdate(
    intent: QuoteIntent,
    change: QuoteDraft.() -> QuoteDraft = { this },
): QuoteContent {
    lateinit var content: QuoteContent
    receive(intent) { draft.change().toState(quoteCollator).also { content = it.content } }
    return content
}

/**
 * 測試用的報價輸入，來源幣別預設是新台幣，不需要匯率
 *
 * @param fromCurrencyCode 來源幣別代碼
 * @param itemPrice 商品金額
 * @param foreignDomesticShipping 來源國的當地運費
 * @param domesticShippingTwd 國內運費
 * @param internationalShippingTwd 國際運費
 * @param targetMarginPercent 目標毛利的百分比
 * @param feeEntries 費用清單
 * @param snapshot 讀到的匯率
 * @return 新的 [QuoteDraft]
 */
internal fun makeQuoteDraft(
    fromCurrencyCode: String = "TWD",
    itemPrice: String = "0",
    foreignDomesticShipping: String = "0",
    domesticShippingTwd: String = "0",
    internationalShippingTwd: String = "0",
    targetMarginPercent: String = "0",
    feeEntries: List<OrderFeeEntry> = emptyList(),
    snapshot: FxRateSnapshot? = null,
) = QuoteDraft(
    fromCurrency = CurrencyCode(fromCurrencyCode),
    amounts = mapOf(
        QuoteAmountField.ITEM_PRICE to itemPrice,
        QuoteAmountField.FOREIGN_DOMESTIC_SHIPPING to foreignDomesticShipping,
        QuoteAmountField.DOMESTIC_SHIPPING_TWD to domesticShippingTwd,
        QuoteAmountField.INTERNATIONAL_SHIPPING_TWD to internationalShippingTwd,
        QuoteAmountField.TARGET_MARGIN_PERCENT to targetMarginPercent,
    ).mapValues { BigDecimal.parseString(it.value) },
    feeEntries = feeEntries,
    snapshot = snapshot,
)

/**
 * 測試用的比例費用
 *
 * @param name 費用名稱
 * @param rate 以小數表示的費率
 * @param rateBase 比例的基準
 * @param rounding 尾數處理方式
 * @param origin 費用來源
 * @return 新的 [OrderFeeEntry]
 */
internal fun makeRateFee(
    name: String,
    rate: String,
    rateBase: FeeRateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding: FeeRounding = FeeRounding.UNROUNDED,
    origin: FeeEntryOrigin = FeeEntryOrigin.OTHER,
) = OrderFeeEntry(
    name = name,
    calculation = FeeCalculation.RATE,
    rateBase = rateBase,
    rounding = rounding,
    value = BigDecimal.parseString(rate),
    origin = origin,
)

/**
 * 測試用的固定金額費用，不處理尾數，來源是使用者自行加入
 *
 * @param name 費用名稱
 * @param amount 新台幣金額
 * @return 新的 [OrderFeeEntry]
 */
internal fun makeFixedFee(name: String, amount: String) = OrderFeeEntry(
    name = name,
    calculation = FeeCalculation.FIXED_AMOUNT,
    rateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding = FeeRounding.UNROUNDED,
    value = BigDecimal.parseString(amount),
    origin = FeeEntryOrigin.OTHER,
)

/**
 * 測試用的費用項目，以收款金額為基準，不處理尾數
 *
 * @param name 費用項目名稱
 * @param calculation 計算方式
 * @param defaultValue 預設的數值
 * @param appliesToNewOrders 是否套用於新訂單
 * @return 新的 [FeeItemInfo]
 */
internal fun makeFeeItem(
    name: String,
    calculation: FeeCalculation = FeeCalculation.RATE,
    defaultValue: String = "0",
    appliesToNewOrders: Boolean = false,
) = FeeItemInfo(
    name = name,
    calculation = calculation,
    rateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding = FeeRounding.UNROUNDED,
    defaultValue = BigDecimal.parseString(defaultValue),
    appliesToNewOrders = appliesToNewOrders,
)
