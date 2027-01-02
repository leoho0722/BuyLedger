package com.leoho.buyledger.shared.presentation.quote

import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.presentation.fx.makeSnapshot
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNull

/**
 * 測試由輸入算出的建議售價與成本明細
 *
 * 不用 `StoreTester`：受測的是由輸入算出畫面內容的純函式，沒有意圖與副作用
 */
class QuoteEstimateTest {

    /** 以收款計算、合計 7% 的兩筆費用 */
    private val chargedAmountFees = listOf(
        makeRateFee(name = "平台手續費", rate = "0.05"),
        makeRateFee(name = "金流手續費", rate = "0.02"),
    )

    /** 驗證沒有匯率，或讀到的匯率沒有來源幣別時，沒有任何數字 */
    @Test
    fun estimate_沒有來源幣別的匯率_回報匯率不可用() {
        // Given
        val withoutRates = makeQuoteDraft(fromCurrencyCode = "KRW", itemPrice = "1000", domesticShippingTwd = "60")
        val withoutKrw = withoutRates.copy(snapshot = makeSnapshot("JPY" to "4.75"))

        // When
        val estimates = listOf(withoutRates, withoutKrw).map(::estimate)

        // Then
        assertEquals(listOf<QuoteEstimate>(QuoteEstimate.RateUnavailable, QuoteEstimate.RateUnavailable), estimates)
    }

    // spectra-scenario: quote-pricing-formula / Entered target matches the reported margin / suggested price by target margin
    /** 驗證建議售價無條件進位到 10 元，毛利率和輸入的目標只差在進位 */
    @Test
    fun estimate_各種目標毛利_售價與毛利率符合目標() {
        // Given
        val withFees = makeQuoteDraft(
            itemPrice = "1000",
            domesticShippingTwd = "100",
            internationalShippingTwd = "75",
            targetMarginPercent = "30",
            feeEntries = listOf(
                makeRateFee(name = "平台手續費", rate = "0.05", rounding = FeeRounding.ROUND_UP),
                makeRateFee(name = "金流手續費", rate = "0.02"),
            ),
        )
        val drafts = listOf(
            makeQuoteDraft(itemPrice = "1000", targetMarginPercent = "0"),
            makeQuoteDraft(itemPrice = "1000", targetMarginPercent = "10"),
            makeQuoteDraft(itemPrice = "1500", targetMarginPercent = "25"),
            makeQuoteDraft(itemPrice = "1000", targetMarginPercent = "30"),
            makeQuoteDraft(itemPrice = "1000", targetMarginPercent = "50"),
            withFees,
        )

        // When
        val results = drafts.map { draft -> available(draft).let { it.suggestedTwd to it.profit } }

        // Then
        val expected = listOf(
            "1000" to QuoteProfit(amountTwd = "0", marginPercent = "0"),
            "1120" to QuoteProfit(amountTwd = "120", marginPercent = "10.71428571"),
            "2000" to QuoteProfit(amountTwd = "500", marginPercent = "25"),
            "1430" to QuoteProfit(amountTwd = "430", marginPercent = "30.06993007"),
            "2000" to QuoteProfit(amountTwd = "1000", marginPercent = "50"),
            "1870" to QuoteProfit(amountTwd = "563.6", marginPercent = "30.13903743"),
        )
        assertEquals<List<Pair<String, QuoteProfit?>>>(expected, results)
    }

    // spectra-scenario: quote-pricing-formula / Fixed and foreign-card-based entries enter the subtotal
    /** 驗證固定金額與以國外刷卡計算的費用先加進小計，再依可分配的比例換算成售價 */
    @Test
    fun estimate_固定金額與國外刷卡費用_先加進小計() {
        // Given
        val draft = makeQuoteDraft(
            itemPrice = "1000",
            domesticShippingTwd = "60",
            internationalShippingTwd = "100",
            targetMarginPercent = "30",
            feeEntries = chargedAmountFees + listOf(
                makeRateFee(name = "刷卡手續費", rate = "0.015", rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT),
                makeFixedFee(name = "包材費", amount = "30"),
                makeRateFee(name = "超商代收", rate = "0.01"),
            ),
        )

        // When
        val result = available(draft)

        // Then
        assertEquals("1950", result.suggestedTwd)
        assertEquals("1361", result.totalCostTwd)
        assertEquals(QuoteProfit(amountTwd = "589", marginPercent = "30.20512821"), result.profit)
    }

    // spectra-scenario: quote-pricing-formula / Reaching the bound produces an explanation, not a number
    /** 驗證目標毛利加上以收款計算的費率達到 100% 時，回報算不出售價而不是數字 */
    @Test
    fun estimate_目標毛利用盡可分配的比例_回報算不出售價() {
        // Given
        val drafts = listOf(
            makeQuoteDraft(itemPrice = "1000", targetMarginPercent = "93", feeEntries = chargedAmountFees),
            makeQuoteDraft(itemPrice = "1000", targetMarginPercent = "100"),
            makeQuoteDraft(itemPrice = "1000", targetMarginPercent = "150"),
        )

        // When
        val estimates = drafts.map(::estimate)

        // Then
        assertEquals(List<QuoteEstimate>(3) { QuoteEstimate.ShareUnavailable }, estimates)
    }

    // spectra-scenario: quote-pricing-formula / Just below the bound still computes
    /** 驗證略低於 100% 時仍然算出售價，不論金額多大 */
    @Test
    fun estimate_目標毛利略低於上限_仍算出售價() {
        // Given
        val withFees =
            makeQuoteDraft(itemPrice = "1000", targetMarginPercent = "92", feeEntries = chargedAmountFees)
        val withoutFees = makeQuoteDraft(itemPrice = "1000", targetMarginPercent = "99")

        // When
        val results = listOf(withFees, withoutFees).map(::available)

        // Then
        assertEquals(listOf("100000", "100000"), results.map { it.suggestedTwd })
        assertEquals(listOf<String?>("92000", "99000"), results.map { it.profit?.amountTwd })
    }

    // spectra-scenario: quote-pricing-formula / A foreign amount that converts to a whole number
    // spectra-scenario: quote-pricing-formula / Item price and shipping that add up to a whole number
    /** 驗證換算後剛好是整數的金額，無條件捨去的費用不會少 1 元；商品與運費先相加再換算 */
    @Test
    fun estimate_換算後剛好是整數_捨去的費用不少一元() {
        // Given
        val fee = makeRateFee(
            name = "刷卡手續費",
            rate = "0.01",
            rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT,
            rounding = FeeRounding.ROUND_DOWN,
        )
        val itemOnly = makeQuoteDraft(
            fromCurrencyCode = "JPY",
            itemPrice = "475",
            feeEntries = listOf(fee),
            snapshot = makeSnapshot("JPY" to "4.75"),
        )
        val withShipping = makeQuoteDraft(
            fromCurrencyCode = "JPY",
            itemPrice = "474",
            foreignDomesticShipping = "1",
            feeEntries = listOf(fee),
            snapshot = makeSnapshot("JPY" to "4.75"),
        )

        // When
        val results = listOf(itemOnly, withShipping).map(::available)

        // Then
        assertEquals("100", results.first().amount("itemCost"))
        assertEquals(listOf("1", "1"), results.map { it.amount("fee:刷卡手續費") })
        assertEquals(listOf("110", "110"), results.map { it.suggestedTwd })
    }

    // spectra-scenario: quote-pricing-formula / A conversion that does not terminate with a whole fee
    /** 驗證換算除不盡、但費用剛好是整數時，無條件捨去的費用不會少 1 元 */
    @Test
    fun estimate_換算除不盡而費用是整數_捨去的費用不少一元() {
        // Given
        val fee = makeRateFee(
            name = "刷卡手續費",
            rate = "0.015",
            rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT,
            rounding = FeeRounding.ROUND_DOWN,
        )
        val draft = makeQuoteDraft(
            fromCurrencyCode = "JPY",
            itemPrice = "15708",
            feeEntries = listOf(fee),
            snapshot = makeSnapshot("JPY" to "4.7124"),
        )

        // When
        val result = available(draft)

        // Then
        assertEquals("3333.3333333333333333333333333333333333", result.amount("itemCost"))
        assertEquals("50", result.amount("fee:刷卡手續費"))
    }

    // spectra-scenario: quote-pricing-formula / A snapshot based on the source currency
    /** 驗證匯率以來源幣別為基準時，金額乘以新台幣的匯率 */
    @Test
    fun estimate_匯率以來源幣別為基準_乘以新台幣匯率() {
        // Given
        val draft = makeQuoteDraft(
            fromCurrencyCode = "USD",
            itemPrice = "19.99",
            snapshot = makeSnapshot("TWD" to "32.45", base = "USD"),
        )

        // When
        val result = available(draft)

        // Then
        assertEquals("648.6755", result.amount("itemCost"))
        assertEquals("650", result.suggestedTwd)
    }

    /** 驗證除不盡的金額都捨去到 38 位有效數字，平台讀得回來 */
    @Test
    fun estimate_換算除不盡_金額捨去到三十八位有效數字() {
        // Given
        val draft = makeQuoteDraft(
            fromCurrencyCode = "JPY",
            itemPrice = "1200",
            internationalShippingTwd = "800",
            snapshot = makeSnapshot("JPY" to "4.75"),
        )

        // When
        val result = available(draft)

        // Then
        val expectedProfit =
            QuoteProfit(amountTwd = "7.36842105263157894736842105263157895", marginPercent = "0.69513406")
        assertEquals("252.63157894736842105263157894736842105", result.amount("itemCost"))
        assertEquals("1052.631578947368421052631578947368421", result.totalCostTwd)
        assertEquals("1060", result.suggestedTwd)
        assertEquals(expectedProfit, result.profit)
    }

    /** 驗證來源國的當地運費換算成新台幣，並計入國外刷卡費用的基準 */
    @Test
    fun estimate_含來源國當地運費_換算並計入國外刷卡基準() {
        // Given
        val draft = makeQuoteDraft(
            fromCurrencyCode = "KRW",
            itemPrice = "100000",
            foreignDomesticShipping = "5000",
            feeEntries = listOf(
                makeRateFee(name = "刷卡手續費", rate = "0.02", rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT),
            ),
            snapshot = makeSnapshot("KRW" to "0.125"),
        )

        // When
        val result = available(draft)

        // Then
        assertEquals("800000", result.amount("itemCost"))
        assertEquals("40000", result.amount("foreignDomesticShipping"))
        assertEquals("16800", result.amount("fee:刷卡手續費"))
        assertEquals("856800", result.totalCostTwd)
    }

    /** 驗證小數金額相加沒有浮點誤差 */
    @Test
    fun estimate_小數金額相加_總成本沒有誤差() {
        // Given
        val draft = makeQuoteDraft(itemPrice = "0.1", domesticShippingTwd = "0.2")

        // When
        val result = available(draft)

        // Then
        assertEquals("0.3", result.totalCostTwd)
    }

    /** 驗證成本明細依商品、三種運費、費用名稱排列，費用以建議售價計算 */
    @Test
    fun estimate_含運費與費用_明細依固定順序排列() {
        // Given
        val draft = makeQuoteDraft(
            itemPrice = "1000",
            domesticShippingTwd = "60",
            internationalShippingTwd = "100",
            targetMarginPercent = "30",
            feeEntries = listOf(
                makeRateFee(name = "金流手續費", rate = "0.02"),
                makeFixedFee(name = "包材費", amount = "30"),
            ),
        )

        // When
        val result = available(draft)

        // Then
        val expected = listOf(
            Triple("itemCost", QuoteCostKind.ItemCost, "1000"),
            Triple("domesticShipping", QuoteCostKind.DomesticShipping, "60"),
            Triple("internationalShipping", QuoteCostKind.InternationalShipping, "100"),
            Triple("foreignDomesticShipping", QuoteCostKind.ForeignDomesticShipping, "0"),
            Triple("fee:包材費", QuoteCostKind.Fee("包材費"), "30"),
            Triple("fee:金流手續費", QuoteCostKind.Fee("金流手續費"), "35"),
        )
        assertEquals<List<Triple<String, QuoteCostKind, String>>>(
            expected,
            result.costLines.map { Triple(it.id, it.kind, it.amountTwd) },
        )
        assertEquals("1225", result.totalCostTwd)
        assertEquals("1750", result.suggestedTwd)
    }

    /** 驗證長條的比例以總成本為分母；總成本不足 1 元時以 1 元為分母，不會放大 */
    @Test
    fun estimate_總成本不足一元_長條比例以一元為分母() {
        // Given
        val belowOne = makeQuoteDraft(itemPrice = "0.5")
        val aboveOne = makeQuoteDraft(
            itemPrice = "600",
            targetMarginPercent = "40",
            feeEntries = listOf(makeRateFee(name = "平台手續費", rate = "0.1")),
        )

        // When
        val belowOneShares = available(belowOne).costLines.map { it.share }
        val aboveOneShares = available(aboveOne).costLines.map { it.share }

        // Then
        assertShares(listOf(0.5, 0.0, 0.0, 0.0), belowOneShares)
        assertShares(listOf(600.0 / 720, 0.0, 0.0, 0.0, 120.0 / 720), aboveOneShares)
    }

    /** 驗證還沒輸入金額時售價是 0，沒有獲利與毛利率，長條的比例都是 0 */
    @Test
    fun estimate_商品金額為零_售價是零而且沒有獲利() {
        // Given
        val draft = makeQuoteDraft(targetMarginPercent = "30")

        // When
        val result = available(draft)

        // Then
        assertEquals("0", result.suggestedTwd)
        assertEquals("0", result.totalCostTwd)
        assertNull(result.profit)
        assertShares(listOf(0.0, 0.0, 0.0, 0.0), result.costLines.map { it.share })
    }

    /** 驗證金額超過能表示的位數時不顯示任何數字，換算後超過時也不當成 0 */
    @Test
    fun estimate_金額超過能表示的位數_不顯示數字() {
        // Given
        val largest = "9".repeat(38)
        val drafts = listOf(
            makeQuoteDraft(itemPrice = largest),
            makeQuoteDraft(
                fromCurrencyCode = "KRW",
                itemPrice = largest,
                snapshot = makeSnapshot("KRW" to "0.125"),
            ),
        )

        // When
        val estimates = drafts.map(::estimate)

        // Then
        assertEquals(List<QuoteEstimate>(2) { QuoteEstimate.OutOfRange }, estimates)
    }

    /**
     * 算出畫面內容的報價結果
     *
     * @param draft 報價的輸入
     * @return 報價的結果
     */
    private fun estimate(draft: QuoteDraft): QuoteEstimate = draft.toState(quoteCollator).content.estimate

    /**
     * 算出建議售價與成本明細
     *
     * @param draft 報價的輸入
     * @return 算得出售價的結果
     * @throws AssertionError 算不出售價時
     */
    private fun available(draft: QuoteDraft): QuoteEstimate.Available =
        assertIs<QuoteEstimate.Available>(estimate(draft))

    /**
     * 找出一項成本的金額
     *
     * @param id 成本的識別字串
     * @return 正規化十進位字串
     * @throws NoSuchElementException 明細沒有這一項時
     */
    private fun QuoteEstimate.Available.amount(id: String): String = costLines.first { it.id == id }.amountTwd

    /**
     * 逐項比對長條的比例，容許浮點數的誤差
     *
     * @param expected 預期的比例
     * @param actual 實際的比例
     * @throws AssertionError 項數不同，或任何一項的誤差過大時
     */
    private fun assertShares(expected: List<Double>, actual: List<Double>) {
        assertEquals(expected.size, actual.size)
        expected.zip(actual).forEach { (lhs, rhs) -> assertEquals(lhs, rhs, absoluteTolerance = 1e-9) }
    }
}
