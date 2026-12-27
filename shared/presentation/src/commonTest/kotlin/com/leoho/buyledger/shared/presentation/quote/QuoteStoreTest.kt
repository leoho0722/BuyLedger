@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.quote

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.currency.FakeCurrencyCatalogProvider
import com.leoho.buyledger.shared.presentation.fx.FakeExchangeRateProvider
import com.leoho.buyledger.shared.presentation.fx.makeRateTable
import com.leoho.buyledger.shared.presentation.fx.makeSnapshot
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.runTest

/** 測試報價頁的 Store：讀取主檔、匯率與幣別清單，以及五個數值欄 */
class QuoteStoreTest {

    /** 由測試送出結果的主檔查詢；每個測試各有一個 */
    private val lookups = FakeLedgerQuerySource<LookupCatalogReadResult>()

    /** 由測試送出結果的匯率；每個測試各有一個 */
    private val exchangeRates = FakeExchangeRateProvider()

    /** 由測試送出內容的幣別清單；每個測試各有一個 */
    private val currencyCatalog = FakeCurrencyCatalogProvider()

    /** 驗證還沒讀取時來源是韓元、數值欄都是 0，沒有選項、費用與報價 */
    @Test
    fun initialState_還沒讀取_來源是韓元而且數值都是零() {
        // 不用 `StoreTester`：受測的是還沒處理任何意圖的狀態
        // Given
        val reducer = QuoteReducer(lookups, exchangeRates, currencyCatalog, quoteCollator)

        // When
        val content = reducer.initialState().content

        // Then
        val expected = QuoteContent(
            rateStatus = QuoteRateStatus.Unavailable(failure = null),
            fromCurrencyCode = "KRW",
            availableCurrencyCodes = listOf("TWD", "KRW", "JPY", "USD", "CNY"),
            amounts = QuoteAmounts(
                itemPrice = "0",
                foreignDomesticShipping = "0",
                domesticShippingTwd = "0",
                internationalShippingTwd = "0",
                targetMarginPercent = "0",
            ),
            orderSource = "",
            orderSourceOptions = emptyList(),
            paymentMethod = "",
            paymentMethodOptions = emptyList(),
            fees = emptyList(),
            feeItemOptions = emptyList(),
            estimate = QuoteEstimate.RateUnavailable,
            presentedPicker = null,
        )
        assertEquals(expected, content)
        assertFalse(content.isPaymentMethodSelectable)
    }

    /** 驗證開始讀取後匯率是載入中，主檔、匯率與幣別清單同時讀取 */
    @Test
    fun send_開始讀取_匯率載入中並讀取三種資料() = testStarted(
        runningEffects =
            setOf(QuoteEffectKey.OBSERVE_CATALOG, QuoteEffectKey.LOAD_RATES, QuoteEffectKey.LOAD_CURRENCY_CODES),
    ) {
        // Given / When
        val content = update(Started) { copy(isLoadingRates = true) }
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(QuoteRateStatus.Loading, content.rateStatus)
        assertEquals(1, lookups.subscriberCount)
        assertEquals(listOf("TWD"), exchangeRates.requestedBaseCodes)
        assertEquals(1, currencyCatalog.requestCount)
    }

    // spectra-scenario: content-truthfulness / Quote calculates normally when a rate is available
    // spectra-scenario: quote-pricing-formula / A rate received from the exchange rate service
    /** 驗證讀到以新台幣為基準的匯率後可以換算，47,123 日圓以 4.7123 換算剛好是 10,000 元 */
    @Test
    fun results_讀到匯率_算出建議售價() = testStarted {
        // Given
        start()
        receiveRates("JPY" to "4.7123")
        update(QuoteIntent.CurrencySelected("JPY")) { copy(fromCurrency = CurrencyCode("JPY")) }

        // When
        val content = enter(QuoteAmountField.ITEM_PRICE, "47123")

        // Then
        val estimate = content.estimate as? QuoteEstimate.Available
        assertEquals(QuoteRateStatus.Usable, content.rateStatus)
        assertEquals("10000", estimate?.costLines?.first()?.amountTwd)
        assertEquals("10000", estimate?.suggestedTwd)
    }

    // spectra-scenario: content-truthfulness / Quote shows an empty state without a usable rate
    // spectra-scenario: content-truthfulness / A dependent screen explains and offers retry
    // spectra-scenario: shared-presentation-store / A network failure while loading rates
    /** 驗證讀取匯率失敗時帶出失敗的類別，報價沒有任何數字 */
    @Test
    fun results_匯率連線失敗_帶出失敗類別而且沒有報價() = testStarted {
        // Given
        start()

        // When
        val content = receiveRatesFailure(NetworkFailure.Transport, faultCode = "Transport")

        // Then
        assertEquals(QuoteRateStatus.Unavailable(NetworkFailure.Transport), content.rateStatus)
        assertEquals(QuoteEstimate.RateUnavailable, content.estimate)
    }

    // spectra-scenario: network-error-handling / A platform implementation raises an unexpected error
    /** 驗證平台丟出約定以外的錯誤時結束載入並帶出無法分類的失敗 */
    @Test
    fun results_平台丟出約定以外的錯誤_結束載入並帶出無法分類() = testStarted {
        // Given
        start()

        // When
        exchangeRates.failUnexpectedly(IllegalStateException("error"))
        val content = receiveUpdate(RatesLoadFailed(NetworkFailure.Unclassified)) {
            copy(isLoadingRates = false, rateFailure = NetworkFailure.Unclassified)
        }

        // Then
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：LOAD_RATES，Unclassified")
        assertEquals(QuoteRateStatus.Unavailable(NetworkFailure.Unclassified), content.rateStatus)
    }

    // spectra-scenario: content-truthfulness / Retry restores content on success
    /** 驗證失敗後重試只重新讀取匯率，成功後恢復報價 */
    @Test
    fun send_匯率失敗後重試_只重讀匯率並恢復報價() = testStarted {
        // Given
        start()
        receiveRatesFailure(NetworkFailure.Http(statusCode = 500), faultCode = "Http")

        // When
        val retrying = update(QuoteIntent.RetryRequested) { copy(isLoadingRates = true, rateFailure = null) }
        val restored = receiveRates("KRW" to "0.125")

        // Then
        assertEquals(QuoteRateStatus.Loading, retrying.rateStatus)
        assertEquals(QuoteRateStatus.Usable, restored.rateStatus)
        assertEquals(2, exchangeRates.requestedBaseCodes.size)
        assertEquals(1, currencyCatalog.requestCount)
    }

    /** 驗證還在讀取匯率時重試或畫面再次出現都不重複讀取 */
    @Test
    fun send_匯率載入中重試或再次出現_不重複讀取() = testStarted {
        // Given
        start()
        update(QuoteIntent.ScreenAppeared) { copy(hasAppeared = true) }

        // When
        update(QuoteIntent.RetryRequested)
        update(QuoteIntent.ScreenAppeared)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, exchangeRates.requestedBaseCodes.size)
        assertEquals(1, currencyCatalog.requestCount)
        receiveRates("KRW" to "0.125")
    }

    /** 驗證已有匯率時，畫面第一次出現不重讀，再次出現只重讀幣別清單 */
    @Test
    fun send_已有匯率時再次出現_只重讀幣別清單() = testStarted {
        // Given
        start()
        receiveRates("KRW" to "0.125")
        update(QuoteIntent.ScreenAppeared) { copy(hasAppeared = true) }
        testScope.testScheduler.runCurrent()
        val readsAfterFirstAppearance = currencyCatalog.requestCount

        // When
        update(QuoteIntent.ScreenAppeared)
        currencyCatalog.succeed(listOf("USD", "JPY"))
        val content = receiveUpdate(CurrencyCodesReceived(listOf("USD", "JPY"))) {
            copy(availableCurrencyCodes = listOf("JPY", "KRW", "USD"))
        }

        // Then
        assertEquals(1, readsAfterFirstAppearance)
        assertEquals(listOf("JPY", "KRW", "USD"), content.availableCurrencyCodes)
        assertEquals(2, currencyCatalog.requestCount)
        assertEquals(1, exchangeRates.requestedBaseCodes.size)
    }

    /** 驗證匯率讀取失敗後畫面再次出現時，匯率與幣別清單都重新讀取 */
    @Test
    fun send_沒有匯率時再次出現_重讀匯率與幣別清單() = testStarted {
        // Given
        start()
        receiveRatesFailure(NetworkFailure.Transport, faultCode = "Transport")
        update(QuoteIntent.ScreenAppeared) { copy(hasAppeared = true) }

        // When
        update(QuoteIntent.ScreenAppeared) { copy(isLoadingRates = true, rateFailure = null) }
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))
        val content = receiveRates("KRW" to "0.125")

        // Then
        assertEquals(QuoteRateStatus.Usable, content.rateStatus)
        assertEquals(2, exchangeRates.requestedBaseCodes.size)
        assertEquals(2, currencyCatalog.requestCount)
    }

    /** 驗證讀取幣別清單丟出錯誤時保留原本的清單 */
    @Test
    fun results_讀取幣別清單失敗_保留原本的清單() = testStarted {
        // Given
        update(Started) { copy(isLoadingRates = true) }

        // When
        currencyCatalog.fail()
        val content = receiveUpdate(CurrencyCodesReceived(emptyList()))

        // Then
        assertEquals(listOf("TWD", "KRW", "JPY", "USD", "CNY"), content.availableCurrencyCodes)
        receiveRates("KRW" to "0.125")
    }

    /** 驗證讀到的匯率沒有來源幣別時不可用，也沒有失敗類別 */
    @Test
    fun results_匯率沒有來源幣別_不可用而且沒有失敗類別() = testStarted {
        // Given
        start()

        // When
        val content = receiveRates("JPY" to "4.75")

        // Then
        assertEquals(QuoteRateStatus.Unavailable(failure = null), content.rateStatus)
        assertEquals(QuoteEstimate.RateUnavailable, content.estimate)
    }

    /** 驗證第一次讀到主檔時帶入套用於新訂單的費用，並列出訂單來源 */
    @Test
    fun results_第一次讀到主檔_帶入新訂單的費用() = testStarted {
        // Given
        start()
        receiveRates("KRW" to "0.125")
        val feeItems = listOf(
            makeFeeItem(name = "金流手續費", defaultValue = "0.02", appliesToNewOrders = true),
            makeFeeItem(name = "代收手續費", defaultValue = "0.01"),
            makeFeeItem(
                name = "包材費",
                calculation = FeeCalculation.FIXED_AMOUNT,
                defaultValue = "30",
                appliesToNewOrders = true,
            ),
        )

        // When
        val content = receiveCatalog(LookupCatalog(orderSourceInfos = makeSources("官網", "蝦皮"), feeItems = feeItems)) {
            copy(
                orderSources = makeSources("官網", "蝦皮"),
                feeItems = feeItems,
                feeEntries = listOf(
                    makeFixedFee(name = "包材費", amount = "30"),
                    makeRateFee(name = "金流手續費", rate = "0.02"),
                ),
            )
        }

        // Then
        val expectedFees = listOf(
            QuoteFee(name = "包材費", calculation = FeeCalculation.FIXED_AMOUNT, value = "30"),
            QuoteFee(name = "金流手續費", calculation = FeeCalculation.RATE, value = "2"),
        )
        assertEquals(expectedFees, content.fees)
        assertEquals(listOf("代收手續費"), content.feeItemOptions)
        assertEquals(listOf("官網", "蝦皮"), content.orderSourceOptions)
    }

    /** 驗證之後主檔改變時只更新選項，使用者刪掉的費用不會再帶入 */
    @Test
    fun results_之後主檔改變_只更新選項() = testStarted {
        // Given
        start()
        receiveRates("KRW" to "0.125")
        val feeItems = listOf(makeFeeItem(name = "金流手續費", defaultValue = "0.02", appliesToNewOrders = true))
        receiveCatalog(LookupCatalog(feeItems = feeItems)) {
            copy(feeItems = feeItems, feeEntries = listOf(makeRateFee(name = "金流手續費", rate = "0.02")))
        }
        update(QuoteIntent.FeeDeleted("金流手續費")) { copy(feeEntries = emptyList()) }

        // When
        val content = receiveCatalog(LookupCatalog(orderSourceInfos = makeSources("蝦皮"), feeItems = feeItems)) {
            copy(orderSources = makeSources("蝦皮"))
        }

        // Then
        assertEquals(emptyList(), content.fees)
        assertEquals(listOf("金流手續費"), content.feeItemOptions)
        assertEquals(listOf("蝦皮"), content.orderSourceOptions)
    }

    /** 驗證費用項目讀取失敗時記錄種類並保留原本的內容，之後第一次讀到才帶入費用 */
    @Test
    fun results_費用項目讀取失敗_記錄種類並在之後讀到時帶入費用() = testStarted {
        // Given
        start()
        receiveRates("KRW" to "0.125")
        val failure = PersistenceFailure.DataCorruption(entity = "fee_item", identifier = "金流手續費", field = "rounding")

        // When
        receiveCatalog(
            LookupCatalog(orderSourceInfos = makeSources("蝦皮")),
            failures = mapOf(LookupCatalogKind.FEE_ITEM to failure),
        ) {
            copy(orderSources = makeSources("蝦皮"), needsCatalogReload = true)
        }
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：OBSERVE_CATALOG，FEE_ITEM，DataCorruption")
        val feeItems = listOf(makeFeeItem(name = "金流手續費", defaultValue = "0.02", appliesToNewOrders = true))
        val content = receiveCatalog(LookupCatalog(orderSourceInfos = makeSources("蝦皮"), feeItems = feeItems)) {
            copy(
                feeItems = feeItems,
                feeEntries = listOf(makeRateFee(name = "金流手續費", rate = "0.02")),
                needsCatalogReload = false,
            )
        }

        // Then
        assertEquals(listOf("金流手續費"), content.fees.map { it.name })
    }

    /** 驗證還沒讀到費用項目就先選好訂單來源與付款方式時，讀到後同時帶入新訂單、來源與付款方式的費用 */
    @Test
    fun results_選好來源後才讀到費用項目_帶入來源與付款方式的費用() = testStarted {
        // Given
        start()
        receiveRates("KRW" to "0.125")
        val source = OrderSourceInfo(
            name = "蝦皮",
            fees = listOf(FeeItemValue("平台手續費", BigDecimal.parseString("0.05"))),
            acceptedPaymentMethods = listOf(
                AcceptedPaymentMethod(
                    paymentMethodName = "信用卡",
                    fees = listOf(FeeItemValue("金流手續費", BigDecimal.parseString("0.02"))),
                ),
            ),
        )
        receiveCatalog(
            LookupCatalog(orderSourceInfos = listOf(source)),
            failures = mapOf(LookupCatalogKind.FEE_ITEM to PersistenceFailure.DatabaseUnavailable),
        ) {
            copy(orderSources = listOf(source), needsCatalogReload = true)
        }
        expectFault(
            StoreFaultKind.LOAD_FAILED,
            detail = "RecordingReducer：OBSERVE_CATALOG，FEE_ITEM，DatabaseUnavailable",
        )
        update(QuoteIntent.OrderSourceSelected("蝦皮")) { copy(orderSource = "蝦皮") }
        update(QuoteIntent.PaymentMethodSelected("信用卡")) { copy(paymentMethod = "信用卡") }

        // When
        val feeItems = listOf(
            makeFeeItem("平台手續費"),
            makeFeeItem("金流手續費"),
            makeFeeItem("包材費", FeeCalculation.FIXED_AMOUNT, defaultValue = "30", appliesToNewOrders = true),
        )
        val content = receiveCatalog(LookupCatalog(orderSourceInfos = listOf(source), feeItems = feeItems)) {
            copy(
                feeItems = feeItems,
                feeEntries = listOf(
                    makeFixedFee(name = "包材費", amount = "30"),
                    makeRateFee(name = "平台手續費", rate = "0.05", origin = FeeEntryOrigin.ORDER_SOURCE),
                    makeRateFee(name = "金流手續費", rate = "0.02", origin = FeeEntryOrigin.PAYMENT_METHOD),
                ),
                needsCatalogReload = false,
            )
        }

        // Then
        val expectedFees = listOf("包材費" to "30", "平台手續費" to "5", "金流手續費" to "2")
        assertEquals(expectedFees, content.fees.map { it.name to it.value })
        assertEquals("信用卡", content.paymentMethod)
    }

    /** 驗證主檔讀取失敗後畫面再次出現時重新讀取，讀到之後再出現就不再讀 */
    @Test
    fun send_主檔讀取失敗後再次出現_重新讀取主檔() = testStarted {
        // Given
        start()
        receiveRates("KRW" to "0.125")
        update(QuoteIntent.ScreenAppeared) { copy(hasAppeared = true) }
        lookups.fail()
        receiveUpdate(CatalogLoadFailed) { copy(needsCatalogReload = true) }
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：OBSERVE_CATALOG，DatabaseUnavailable")

        // When
        appearAgain()
        val reloadsAfterFailure = lookups.reloadCount
        receiveCatalog(LookupCatalog(orderSourceInfos = makeSources("蝦皮"))) {
            copy(orderSources = makeSources("蝦皮"), feeItems = emptyList(), needsCatalogReload = false)
        }
        appearAgain()

        // Then
        assertEquals(1, reloadsAfterFailure)
        assertEquals(1, lookups.reloadCount)
    }

    /** 驗證訂單來源讀取失敗時保留原本的來源，沒有用到的主檔失敗不記錄 */
    @Test
    fun results_訂單來源讀取失敗_保留原本的來源() = testStarted {
        // Given
        start()
        receiveRates("KRW" to "0.125")
        receiveCatalog(LookupCatalog(orderSourceInfos = makeSources("蝦皮"))) {
            copy(orderSources = makeSources("蝦皮"), feeItems = emptyList())
        }

        // When
        val content = receiveCatalog(
            LookupCatalog(),
            failures = mapOf(
                LookupCatalogKind.ORDER_SOURCE to PersistenceFailure.DatabaseUnavailable,
                LookupCatalogKind.CATEGORY to PersistenceFailure.DatabaseUnavailable,
            ),
        ) {
            copy(needsCatalogReload = true)
        }

        // Then
        expectFault(
            StoreFaultKind.LOAD_FAILED,
            detail = "RecordingReducer：OBSERVE_CATALOG，ORDER_SOURCE，DatabaseUnavailable",
        )
        assertEquals(listOf("蝦皮"), content.orderSourceOptions)
    }

    /** 驗證整次讀取主檔失敗時只記錄種類，保留原本的選項，訂閱仍在 */
    @Test
    fun results_整次讀取主檔失敗_保留選項並記錄種類() = testStarted {
        // Given
        start()
        receiveRates("KRW" to "0.125")
        receiveCatalog(LookupCatalog(orderSourceInfos = makeSources("蝦皮"))) {
            copy(orderSources = makeSources("蝦皮"), feeItems = emptyList())
        }

        // When
        lookups.fail()
        val content = receiveUpdate(CatalogLoadFailed) { copy(needsCatalogReload = true) }

        // Then
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：OBSERVE_CATALOG，DatabaseUnavailable")
        assertEquals(listOf("蝦皮"), content.orderSourceOptions)
        assertEquals(1, lookups.subscriberCount)
    }

    /** 驗證 1,200 日圓以 4.75 換算並加上國際運費 800 元時，每個金額都捨去到平台讀得回的位數 */
    @Test
    fun send_日圓金額加上國際運費_算出除不盡的報價() = testStarted {
        // Given
        start()
        receiveRates("JPY" to "4.75")
        update(QuoteIntent.CurrencySelected("JPY")) { copy(fromCurrency = CurrencyCode("JPY")) }

        // When
        enter(QuoteAmountField.ITEM_PRICE, "1200")
        val content = enter(QuoteAmountField.INTERNATIONAL_SHIPPING_TWD, "800")

        // Then
        val estimate = content.estimate as? QuoteEstimate.Available
        assertEquals("1060", estimate?.suggestedTwd)
        assertEquals("1052.631578947368421052631578947368421", estimate?.totalCostTwd)
        assertEquals("7.36842105263157894736842105263157895", estimate?.profit?.amountTwd)
    }

    /** 驗證五個數值欄各自更新，小數照輸入保留 */
    @Test
    fun send_修改數值欄_各自更新() = testQuote {
        // Given / When
        enter(QuoteAmountField.ITEM_PRICE, "1200.5")
        enter(QuoteAmountField.FOREIGN_DOMESTIC_SHIPPING, "2")
        enter(QuoteAmountField.DOMESTIC_SHIPPING_TWD, "60")
        enter(QuoteAmountField.INTERNATIONAL_SHIPPING_TWD, "800")
        val content = enter(QuoteAmountField.TARGET_MARGIN_PERCENT, "12.5")

        // Then
        val expected = QuoteAmounts(
            itemPrice = "1200.5",
            foreignDomesticShipping = "2",
            domesticShippingTwd = "60",
            internationalShippingTwd = "800",
            targetMarginPercent = "12.5",
        )
        assertEquals(expected, content.amounts)
    }

    /** 驗證五個數值欄輸入負數時都當作 0 */
    @Test
    fun send_五個數值欄輸入負數_都當作零() = testQuote(
        draft = makeQuoteDraft(
            itemPrice = "1000",
            foreignDomesticShipping = "10",
            domesticShippingTwd = "60",
            internationalShippingTwd = "100",
            targetMarginPercent = "30",
        ),
    ) {
        // Given / When
        val contents = QuoteAmountField.entries.map { field ->
            update(QuoteIntent.AmountChanged(field, "-1")) { copy(amounts = amounts + (field to BigDecimal.ZERO)) }
        }

        // Then
        val expected = QuoteAmounts(
            itemPrice = "0",
            foreignDomesticShipping = "0",
            domesticShippingTwd = "0",
            internationalShippingTwd = "0",
            targetMarginPercent = "0",
        )
        assertEquals(expected, contents.last().amounts)
    }

    /** 驗證讀不懂的數值不改變狀態，也不當成 0 */
    @Test
    fun send_讀不懂的數值_狀態不變() = testQuote(draft = makeQuoteDraft(itemPrice = "1000")) {
        // Given / When / Then
        for (text in listOf("", "abc", "1e5", "1,000", "9".repeat(39))) {
            val content = update(QuoteIntent.AmountChanged(QuoteAmountField.ITEM_PRICE, text))
            assertEquals("1000", content.amounts.itemPrice)
        }
    }

    // spectra-scenario: quote-pricing-formula / Lowering the target restores the figures
    /** 驗證目標毛利到達上限時沒有數字，降到上限以下後恢復售價、獲利與毛利率 */
    @Test
    fun send_目標毛利由上限降到上限以下_恢復報價() = testQuote(draft = makeQuoteDraft(itemPrice = "100")) {
        // Given
        val atBound = enter(QuoteAmountField.TARGET_MARGIN_PERCENT, "100")

        // When
        val content = enter(QuoteAmountField.TARGET_MARGIN_PERCENT, "25")

        // Then
        val estimate = content.estimate as? QuoteEstimate.Available
        assertEquals(QuoteEstimate.ShareUnavailable, atBound.estimate)
        assertEquals("140", estimate?.suggestedTwd)
        assertEquals(QuoteProfit(amountTwd = "40", marginPercent = "28.57142857"), estimate?.profit)
    }

    /** 驗證切換來源幣別時以同一份匯率重算，不重新讀取 */
    @Test
    fun send_切換來源幣別_以同一份匯率重算() = testStarted {
        // Given
        start()
        receiveRates("KRW" to "0.125", "JPY" to "0.2")
        val before = enter(QuoteAmountField.ITEM_PRICE, "1000")

        // When
        val after = update(QuoteIntent.CurrencySelected("JPY")) { copy(fromCurrency = CurrencyCode("JPY")) }

        // Then
        assertEquals("8000", (before.estimate as? QuoteEstimate.Available)?.totalCostTwd)
        assertEquals("5000", (after.estimate as? QuoteEstimate.Available)?.totalCostTwd)
        assertEquals(1, exchangeRates.requestedBaseCodes.size)
    }

    /** 驗證建立 Store 後不必送意圖就開始讀取，關閉後停止訂閱並取消讀取匯率 */
    @Test
    fun makeQuoteStore_建立後_立刻開始讀取而且關閉後停止() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式
        // Given
        val reporter = RecordingFaultReporter()

        // When
        val store = makeQuoteStore(
            runtime = makeTestRuntime(reporter),
            lookups = lookups,
            exchangeRates = exchangeRates,
            currencyCatalog = currencyCatalog,
            nameCollator = quoteCollator,
        )
        lookups.succeed(LookupCatalogReadResult(LookupCatalog(orderSourceInfos = makeSources("蝦皮")), emptyMap()))
        testScheduler.runCurrent()
        val subscribersWhileOpen = lookups.subscriberCount
        val content = store.state.value.content
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, subscribersWhileOpen)
        assertEquals(QuoteRateStatus.Loading, content.rateStatus)
        assertEquals(listOf("蝦皮"), content.orderSourceOptions)
        assertEquals(0, lookups.subscriberCount)
        assertEquals(1, exchangeRates.cancelledCount)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /**
     * 以窮舉的方式測試會讀取資料的報價頁，讀取的來源是這個測試類別的三個替身
     *
     * @param runningEffects 測試結束時預期還在執行的副作用，預設只剩主檔的訂閱
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testStarted(
        runningEffects: Set<EffectKey> = setOf(QuoteEffectKey.OBSERVE_CATALOG),
        body: suspend QuoteTester.() -> Unit,
    ): TestResult = testQuote(
        lookups = lookups,
        exchangeRates = exchangeRates,
        currencyCatalog = currencyCatalog,
        runningEffects = runningEffects,
        body = body,
    )

    /** 開始讀取，幣別清單沒有快取，主檔與匯率還沒有結果 */
    private fun QuoteTester.start() {
        update(Started) { copy(isLoadingRates = true) }
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))
    }

    /** 畫面再次出現；已有匯率，幣別清單沒有快取 */
    private fun QuoteTester.appearAgain() {
        update(QuoteIntent.ScreenAppeared)
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))
    }

    /**
     * 讓等待中的匯率讀取成功，並說明讀到的匯率
     *
     * @param rates 幣別代碼與 1 新台幣可換的數量
     * @return 讀到匯率後的畫面內容
     */
    private fun QuoteTester.receiveRates(vararg rates: Pair<String, String>): QuoteContent {
        exchangeRates.succeed(makeRateTable(*rates))
        return receiveUpdate(RatesReceived(makeSnapshot(*rates))) {
            copy(isLoadingRates = false, rateFailure = null, snapshot = makeSnapshot(*rates))
        }
    }

    /**
     * 讓等待中的匯率讀取失敗，並說明失敗的類別與紀錄
     *
     * @param failure 失敗的類別
     * @param faultCode 預期記錄的種類
     * @return 失敗後的畫面內容
     */
    private fun QuoteTester.receiveRatesFailure(failure: NetworkFailure, faultCode: String): QuoteContent {
        exchangeRates.fail(failure)
        val content = receiveUpdate(RatesLoadFailed(failure)) { copy(isLoadingRates = false, rateFailure = failure) }
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：LOAD_RATES，$faultCode")
        return content
    }

    /**
     * 由查詢送出主檔，並說明輸入的變化
     *
     * @param catalog 讀到的主檔
     * @param failures 讀取失敗的種類
     * @param change 由目前的輸入算出預期的輸入；不傳代表不變
     * @return 讀到主檔後的畫面內容
     */
    private fun QuoteTester.receiveCatalog(
        catalog: LookupCatalog,
        failures: Map<LookupCatalogKind, PersistenceFailure> = emptyMap(),
        change: QuoteDraft.() -> QuoteDraft = { this },
    ): QuoteContent {
        val result = LookupCatalogReadResult(catalog, failures)
        lookups.succeed(result)
        return receiveUpdate(CatalogReceived(result), change)
    }

    /**
     * 輸入一個數值欄，並說明新的值
     *
     * @param field 數值欄
     * @param value 輸入的十進位字串
     * @return 處理後的畫面內容
     */
    private fun QuoteTester.enter(field: QuoteAmountField, value: String): QuoteContent =
        update(QuoteIntent.AmountChanged(field, value)) {
            copy(amounts = amounts + (field to BigDecimal.parseString(value)))
        }

    /**
     * 只有名稱的訂單來源
     *
     * @param names 訂單來源名稱
     * @return 沒有費用與付款方式的訂單來源
     */
    private fun makeSources(vararg names: String): List<OrderSourceInfo> =
        names.map { OrderSourceInfo(name = it, fees = emptyList(), acceptedPaymentMethods = emptyList()) }
}
