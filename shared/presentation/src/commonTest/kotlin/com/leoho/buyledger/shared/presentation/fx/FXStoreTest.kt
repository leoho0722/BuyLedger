@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.fx

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.ExchangeRateTable
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.RecordingFaultReporter
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.currency.MockCurrencyCatalogProvider
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 測試匯率頁的 Store：讀取、換算、來源幣別、失敗與重試 */
class FXStoreTest {

    /** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 由測試送出結果的匯率；每個測試各有一個 */
    private val exchangeRates = MockExchangeRateProvider()

    /** 由測試送出內容的幣別清單；每個測試各有一個 */
    private val currencyCatalog = MockCurrencyCatalogProvider()

    /** 1 新台幣可換 0.2 日圓或 0.125 韓元的匯率表 */
    private val rateTable = makeRateTable("TWD" to "1", "JPY" to "0.2", "KRW" to "0.125")

    /** 測試用到的匯率 (1 新台幣可換的數量)，以及 1 單位換得的新台幣 */
    private val expectedTwdRates = mapOf(
        "1" to "1",
        "0.2" to "5",
        "0.125" to "8",
        "0.25" to "4",
        "4.4" to "0.22727272727272727272727272727272727272",
        "0.0313" to "31.94888178913738019169329073482428115",
    )

    /** 驗證還沒讀取時來源是韓元、金額是 150,000，匯率與換算金額都沒有值 */
    @Test
    fun initialState_還沒讀取_來源是韓元而且沒有匯率() {
        // 不用 `StoreTester`：受測的是還沒處理任何意圖的狀態
        // Given
        val reducer = FXReducer(exchangeRates, currencyCatalog, collator)

        // When
        val content = reducer.initialState().content

        // Then
        val expected = FXContent(
            isLoading = false,
            loadFailure = null,
            rateEpochMillis = null,
            rateSource = null,
            fromCurrencyCode = "KRW",
            amount = "150000",
            rate = null,
            convertedTwd = null,
            listedRates = listOf("KRW", "JPY", "USD", "CNY").map { FXListedRate(currencyCode = it, rate = null) },
            availableCurrencyCodes = listOf("TWD", "KRW", "JPY", "USD", "CNY"),
            isCurrencyPickerPresented = false,
        )
        assertEquals(expected, content)
    }

    /** 驗證開始讀取後是載入中，匯率以新台幣為基準，幣別清單也同時讀取 */
    @Test
    fun send_開始讀取_載入中而且以新台幣為基準() = testFX(
        runningEffects = setOf(FXEffectKey.LOAD_RATES, FXEffectKey.LOAD_CURRENCY_CODES),
    ) {
        // Given / When
        val content = update(Started) { copy(isLoading = true) }
        testScope.testScheduler.runCurrent()

        // Then
        assertTrue(content.isLoading)
        assertEquals(listOf("TWD"), exchangeRates.requestedBaseCodes)
        assertEquals(1, currencyCatalog.requestCount)
    }

    /** 驗證讀到匯率後顯示匯率時間、換算金額與每個幣別的匯率，沒有匯率的幣別沒有值 */
    @Test
    fun results_讀到匯率_顯示換算金額與匯率清單() = testFX {
        // Given / When
        val content = loadRates(rateTable)

        // Then
        val expected = FXContent(
            isLoading = false,
            loadFailure = null,
            rateEpochMillis = FIXTURE_RATE_EPOCH_MILLIS,
            rateSource = null,
            fromCurrencyCode = "KRW",
            amount = "150000",
            rate = "8",
            convertedTwd = "1200000",
            listedRates = listOf(
                FXListedRate(currencyCode = "KRW", rate = "8"),
                FXListedRate(currencyCode = "JPY", rate = "5"),
                FXListedRate(currencyCode = "USD", rate = null),
                FXListedRate(currencyCode = "CNY", rate = null),
            ),
            availableCurrencyCodes = listOf("TWD", "KRW", "JPY", "USD", "CNY"),
            isCurrencyPickerPresented = false,
        )
        assertEquals(expected, content)
    }

    // spectra-scenario: backend-client-access / The backend has moved to another provider
    /** 驗證顯示服務提供的來源名稱，重新讀取後換成新的名稱 */
    @Test
    fun results_重新讀取後換了來源_顯示新的來源() = testFX {
        // Given
        val first = loadRates(makeRateTable("KRW" to "0.125", source = "ExchangeRate-API"))
        update(FXIntent.RetryRequested) { copy(isLoading = true) }
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))

        // When
        val second = receiveRates(makeRateTable("KRW" to "0.25", source = "Another Provider"))

        // Then
        assertEquals("ExchangeRate-API", first.rateSource)
        assertEquals("Another Provider", second.rateSource)
    }

    // spectra-scenario: backend-client-access / The response names no provider
    /** 驗證服務沒有提供來源名稱時匯率照常使用，也不沿用上一次的名稱 */
    @Test
    fun results_重新讀取後沒有來源_不沿用上一次的來源() = testFX {
        // Given
        loadRates(makeRateTable("KRW" to "0.125", source = "ExchangeRate-API"))
        update(FXIntent.RetryRequested) { copy(isLoading = true) }
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))

        // When
        val content = receiveRates(makeRateTable("KRW" to "0.25"))

        // Then
        assertNull(content.rateSource)
        assertEquals("600000", content.convertedTwd)
    }

    /** 驗證切換來源幣別時以已經讀到的匯率重算，不重新讀取 */
    @Test
    fun send_切換來源幣別_以同一份匯率重算() = testFX {
        // Given
        loadRates(rateTable)

        // When
        val content = update(FXIntent.CurrencySelected("JPY")) { copy(fromCurrency = CurrencyCode("JPY")) }

        // Then
        assertEquals("JPY", content.fromCurrencyCode)
        assertEquals("5", content.rate)
        assertEquals("750000", content.convertedTwd)
        assertEquals(1, exchangeRates.requestedBaseCodes.size)
    }

    /** 驗證輸入金額或點選快捷金額後立刻更新換算金額 */
    @Test
    fun send_改變金額_更新換算金額() = testFX {
        // Given
        loadRates(rateTable)

        // When
        val content = update(FXIntent.AmountChanged("100000")) { copy(amount = BigDecimal.fromInt(100_000)) }

        // Then
        assertEquals("100000", content.amount)
        assertEquals("800000", content.convertedTwd)
    }

    // spectra-scenario: quote-pricing-formula / The exchange rate screen converts like the quote
    /** 驗證 33 日圓以 4.4 換算剛好是 7.5 元，不因為先算匯率的倒數而略小 */
    @Test
    fun send_輸入三十三日圓_剛好換算為七點五元() = testFX {
        // Given
        loadRates(makeRateTable("JPY" to "4.4"))
        update(FXIntent.CurrencySelected("JPY")) { copy(fromCurrency = CurrencyCode("JPY")) }

        // When
        val content = update(FXIntent.AmountChanged("33")) { copy(amount = BigDecimal.fromInt(33)) }

        // Then
        assertEquals("7.5", content.convertedTwd)
    }

    /** 驗證除不盡的換算金額捨去到平台讀得回的 38 位有效數字 */
    @Test
    fun send_匯率除不盡_捨去到三十八位有效數字() = testFX {
        // Given
        loadRates(makeRateTable("USD" to "0.0313"))
        update(FXIntent.CurrencySelected("USD")) { copy(fromCurrency = CurrencyCode("USD")) }

        // When
        val content = update(FXIntent.AmountChanged("100")) { copy(amount = BigDecimal.fromInt(100)) }

        // Then
        assertEquals("3194.888178913738019169329073482428115", content.convertedTwd)
    }

    /** 驗證換算金額的整數部分超過能表示的位數時沒有值，匯率仍然顯示 */
    @Test
    fun send_換算金額超過位數_沒有換算金額() = testFX {
        // Given
        loadRates(rateTable)
        val amount = "9".repeat(38)

        // When
        val content = update(FXIntent.AmountChanged(amount)) { copy(amount = BigDecimal.parseString(amount)) }

        // Then
        assertEquals(amount, content.amount)
        assertEquals("8", content.rate)
        assertNull(content.convertedTwd)
    }

    /** 驗證來源是新台幣時不需要讀到的匯率，換算金額等於輸入的金額 */
    @Test
    fun send_還沒讀到匯率時選新台幣_換算金額等於輸入金額() = testFX {
        // Given
        update(Started) { copy(isLoading = true) }

        // When
        val content = update(FXIntent.CurrencySelected("TWD")) { copy(fromCurrency = CurrencyCode.TWD) }

        // Then
        assertEquals("1", content.rate)
        assertEquals("150000", content.convertedTwd)
        assertNull(content.rateEpochMillis)
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))
        receiveRates(rateTable)
    }

    /** 驗證讀不懂的金額不改變狀態，也不當成 0 */
    @Test
    fun send_讀不懂的金額_狀態不變() = testFX {
        // Given
        loadRates(rateTable)

        // When / Then
        for (text in listOf("", "abc", "1e5", "1,000", "9".repeat(39))) {
            val content = update(FXIntent.AmountChanged(text))
            assertEquals("150000", content.amount)
        }
    }

    /** 驗證讀到的幣別清單補上來源幣別並排序，匯率清單不含新台幣 */
    @Test
    fun results_讀到幣別清單_補上來源幣別並排序() = testFX {
        // Given
        update(Started) { copy(isLoading = true) }

        // When
        currencyCatalog.succeed(listOf("USD", "TWD", "JPY", "USD"))
        val content = receiveUpdate(CurrencyCodesReceived(listOf("USD", "TWD", "JPY", "USD"))) {
            copy(availableCurrencyCodes = listOf("JPY", "KRW", "TWD", "USD"))
        }

        // Then
        assertEquals(listOf("JPY", "KRW", "TWD", "USD"), content.availableCurrencyCodes)
        assertEquals(listOf("JPY", "KRW", "USD"), content.listedRates.map { it.currencyCode })
        receiveRates(rateTable)
    }

    /** 驗證讀取幣別清單丟出錯誤時保留原本的清單，匯率照常讀取 */
    @Test
    fun results_讀取幣別清單失敗_保留原本的清單() = testFX {
        // Given
        update(Started) { copy(isLoading = true) }

        // When
        currencyCatalog.fail()
        val content = receiveUpdate(CurrencyCodesReceived(emptyList()))

        // Then
        assertEquals(listOf("TWD", "KRW", "JPY", "USD", "CNY"), content.availableCurrencyCodes)
        receiveRates(rateTable)
    }

    /** 驗證點選來源幣別開啟選擇器，選定後換成新的幣別並關閉 */
    @Test
    fun send_開啟選擇器後選定幣別_更新幣別並關閉選擇器() = testFX {
        // Given
        val presented = update(FXIntent.CurrencyPickerTapped) { copy(isCurrencyPickerPresented = true) }

        // When
        val selected = update(FXIntent.CurrencySelected("JPY")) {
            copy(fromCurrency = CurrencyCode("JPY"), isCurrencyPickerPresented = false)
        }

        // Then
        assertTrue(presented.isCurrencyPickerPresented)
        assertEquals("JPY", selected.fromCurrencyCode)
        assertFalse(selected.isCurrencyPickerPresented)
    }

    /** 驗證沒有選擇就關閉選擇器時保留來源幣別 */
    @Test
    fun send_沒有選擇就關閉選擇器_保留來源幣別() = testFX {
        // Given
        update(FXIntent.CurrencyPickerTapped) { copy(isCurrencyPickerPresented = true) }

        // When
        val content = update(FXIntent.PickerDismissed) { copy(isCurrencyPickerPresented = false) }

        // Then
        assertEquals("KRW", content.fromCurrencyCode)
        assertFalse(content.isCurrencyPickerPresented)
    }

    // spectra-scenario: shared-presentation-store / A network failure while loading rates
    // spectra-scenario: content-truthfulness / Exchange rate failure offers retry
    /** 驗證讀取匯率失敗時結束載入並帶出失敗的類別，沒有任何匯率 */
    @Test
    fun results_匯率連線失敗_結束載入並帶出失敗類別() = testFX {
        // Given
        start()

        // When
        val content = receiveFailure(NetworkFailure.Transport, faultCode = "Transport")

        // Then
        assertFalse(content.isLoading)
        assertEquals(NetworkFailure.Transport, content.loadFailure)
        assertNull(content.rate)
        assertNull(content.convertedTwd)
    }

    // spectra-scenario: network-error-handling / A platform implementation raises an unexpected error
    /** 驗證平台丟出約定以外的錯誤時結束載入並帶出無法分類的失敗 */
    @Test
    fun results_平台丟出約定以外的錯誤_結束載入並帶出無法分類() = testFX {
        // Given
        start()

        // When
        exchangeRates.failUnexpectedly(IllegalStateException("error"))
        val content = receiveUpdate(RatesLoadFailed(NetworkFailure.Unclassified)) {
            copy(isLoading = false, loadFailure = NetworkFailure.Unclassified)
        }

        // Then
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：LOAD_RATES，Unclassified")
        assertFalse(content.isLoading)
        assertEquals(NetworkFailure.Unclassified, content.loadFailure)
    }

    // spectra-scenario: content-truthfulness / Retry restores content on success
    /** 驗證失敗後重試會重新讀取匯率與幣別清單，成功後清除失敗並顯示換算金額 */
    @Test
    fun send_失敗後重試_重新讀取並恢復內容() = testFX {
        // Given
        start()
        receiveFailure(NetworkFailure.Http(statusCode = 500), faultCode = "Http")

        // When
        val retrying = update(FXIntent.RetryRequested) { copy(isLoading = true, loadFailure = null) }
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))
        val restored = receiveRates(rateTable)

        // Then
        assertTrue(retrying.isLoading)
        assertNull(retrying.loadFailure)
        assertEquals("1200000", restored.convertedTwd)
        assertEquals(2, exchangeRates.requestedBaseCodes.size)
        assertEquals(2, currencyCatalog.requestCount)
    }

    /** 驗證還在讀取時重試或畫面再次出現都不重複讀取 */
    @Test
    fun send_讀取中重試或再次出現_不重複讀取() = testFX {
        // Given
        update(Started) { copy(isLoading = true) }
        update(FXIntent.ScreenAppeared) { copy(hasAppeared = true) }

        // When
        update(FXIntent.RetryRequested)
        update(FXIntent.ScreenAppeared)
        testScope.testScheduler.runCurrent()

        // Then
        assertEquals(1, exchangeRates.requestedBaseCodes.size)
        assertEquals(1, currencyCatalog.requestCount)
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))
        receiveRates(rateTable)
    }

    /** 驗證畫面第一次出現不重讀，之後再出現才重新讀取，期間保留原本的匯率 */
    @Test
    fun send_畫面第二次出現_重新讀取並保留原本的匯率() = testFX {
        // Given
        loadRates(rateTable)
        update(FXIntent.ScreenAppeared) { copy(hasAppeared = true) }
        testScope.testScheduler.runCurrent()
        val readsAfterFirstAppearance = exchangeRates.requestedBaseCodes.size

        // When
        val reloading = update(FXIntent.ScreenAppeared) { copy(isLoading = true) }
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))
        receiveRates(makeRateTable("KRW" to "0.25"))

        // Then
        assertEquals(1, readsAfterFirstAppearance)
        assertEquals("1200000", reloading.convertedTwd)
        assertEquals(2, exchangeRates.requestedBaseCodes.size)
    }

    /** 驗證已經有匯率時重新讀取失敗，保留原本的匯率與它的來源，並帶出失敗的類別 */
    @Test
    fun results_重新讀取失敗_保留原本的匯率() = testFX {
        // Given
        loadRates(makeRateTable("KRW" to "0.125", source = "ExchangeRate-API"))
        update(FXIntent.RetryRequested) { copy(isLoading = true) }
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))

        // When
        val content = receiveFailure(NetworkFailure.QuotaExceeded, faultCode = "QuotaExceeded")

        // Then
        assertEquals(NetworkFailure.QuotaExceeded, content.loadFailure)
        assertEquals("1200000", content.convertedTwd)
        assertEquals(FIXTURE_RATE_EPOCH_MILLIS, content.rateEpochMillis)
        assertEquals("ExchangeRate-API", content.rateSource)
    }

    /** 驗證匯率表裡讀不懂的匯率略過並記錄一次，那個幣別沒有匯率，其他幣別照常換算 */
    @Test
    fun results_有讀不懂的匯率_略過並記錄() = testFX {
        // Given
        start()

        // When
        val readable = RatesReceived(
            snapshot = makeSnapshot("KRW" to "0.125"),
            twdRates = mapOf("TWD" to "1", "KRW" to "8"),
            source = null,
        )
        exchangeRates.succeed(makeRateTable("KRW" to "0.125", "JPY" to "abc"))
        val content = receiveUpdate(readable) {
            copy(isLoading = false, snapshot = readable.snapshot, twdRates = readable.twdRates)
        }

        // Then
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：LOAD_RATES，UnreadableRate")
        assertEquals("1200000", content.convertedTwd)
        assertNull(content.listedRates.first { it.currencyCode == "JPY" }.rate)
    }

    /** 驗證建立 Store 後不必送意圖就開始讀取，讀到後顯示換算金額 */
    @Test
    fun makeFXStore_建立後_立刻開始讀取() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式
        // Given
        val reporter = RecordingFaultReporter()
        exchangeRates.succeed(rateTable)
        currencyCatalog.succeed(listOf("KRW", "TWD"))

        // When
        val store = makeFXStore(makeTestRuntime(reporter), exchangeRates, currencyCatalog, collator)
        val isLoadingAtFirst = store.state.value.content.isLoading
        testScheduler.runCurrent()
        val content = store.state.value.content
        store.close()
        testScheduler.runCurrent()

        // Then
        assertTrue(isLoadingAtFirst)
        assertEquals("1200000", content.convertedTwd)
        assertEquals(listOf("KRW", "TWD"), content.availableCurrencyCodes)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /** 驗證關閉時取消還在等待的匯率讀取，不當成失敗回報 */
    @Test
    fun close_讀取匯率中_取消讀取() = runTest {
        // 不用 `StoreTester`：它在測試結束時才關閉 Store，看不到關閉後的取消
        // Given
        val reporter = RecordingFaultReporter()
        val store = makeFXStore(makeTestRuntime(reporter), exchangeRates, currencyCatalog, collator)
        testScheduler.runCurrent()

        // When
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, exchangeRates.cancelledCount)
        assertEquals(emptyList(), reporter.faults.toList())
    }

    /**
     * 以窮舉的方式測試匯率頁的 reducer，匯率是 [exchangeRates]、幣別清單是 [currencyCatalog]
     *
     * @param runningEffects 測試結束時預期還在讀取的副作用
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testFX(
        runningEffects: Set<EffectKey> = emptySet(),
        body: suspend StoreTester<FXState, FXIntent, FXOutput>.() -> Unit,
    ): TestResult = testStore(
        makeReducer = { FXReducer(exchangeRates, currencyCatalog, collator) },
        runningEffects = runningEffects,
        body = body,
    )

    /**
     * 送出意圖並說明輸入的變化
     *
     * @param intent 要送出的意圖
     * @param change 由目前的輸入算出預期的輸入；不傳代表不變
     * @return 處理後的畫面內容
     */
    private fun StoreTester<FXState, FXIntent, FXOutput>.update(
        intent: FXIntent,
        change: FXDraft.() -> FXDraft = { this },
    ): FXContent {
        lateinit var content: FXContent
        send(intent) { draft.change().toState().also { content = it.content } }
        return content
    }

    /**
     * 說明副作用回報的意圖與輸入的變化
     *
     * @param intent 預期回報的意圖
     * @param change 由目前的輸入算出預期的輸入；不傳代表不變
     * @return 處理後的畫面內容
     */
    private fun StoreTester<FXState, FXIntent, FXOutput>.receiveUpdate(
        intent: FXIntent,
        change: FXDraft.() -> FXDraft = { this },
    ): FXContent {
        lateinit var content: FXContent
        receive(intent) { draft.change().toState().also { content = it.content } }
        return content
    }

    /** 開始讀取，幣別清單沒有快取，匯率還沒有結果 */
    private fun StoreTester<FXState, FXIntent, FXOutput>.start() {
        update(Started) { copy(isLoading = true) }
        currencyCatalog.succeed(emptyList())
        receiveUpdate(CurrencyCodesReceived(emptyList()))
    }

    /**
     * 開始讀取並讀到匯率
     *
     * @param table 讀到的匯率表，基準是新台幣
     * @return 讀到匯率後的畫面內容
     */
    private fun StoreTester<FXState, FXIntent, FXOutput>.loadRates(table: ExchangeRateTable): FXContent {
        start()
        return receiveRates(table)
    }

    /**
     * 讓等待中的讀取成功，並說明讀到的匯率
     *
     * @param table 讀到的匯率表，基準是新台幣
     * @return 讀到匯率後的畫面內容
     */
    private fun StoreTester<FXState, FXIntent, FXOutput>.receiveRates(table: ExchangeRateTable): FXContent {
        val snapshot = makeSnapshot(*table.rates.map { it.currencyCode to it.rate }.toTypedArray())
        val twdRates = mapOf("TWD" to "1") +
            table.rates.associate { it.currencyCode to expectedTwdRates.getValue(it.rate) }
        exchangeRates.succeed(table)
        return receiveUpdate(RatesReceived(snapshot, twdRates, table.source)) {
            copy(
                isLoading = false,
                loadFailure = null,
                snapshot = snapshot,
                twdRates = twdRates,
                rateSource = table.source,
            )
        }
    }

    /**
     * 讓等待中的讀取失敗，並說明失敗的類別與紀錄
     *
     * @param failure 失敗的類別
     * @param faultCode 預期記錄的種類
     * @return 失敗後的畫面內容
     */
    private fun StoreTester<FXState, FXIntent, FXOutput>.receiveFailure(
        failure: NetworkFailure,
        faultCode: String,
    ): FXContent {
        exchangeRates.fail(failure)
        val content = receiveUpdate(RatesLoadFailed(failure)) { copy(isLoading = false, loadFailure = failure) }
        expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：LOAD_RATES，$faultCode")
        return content
    }
}
