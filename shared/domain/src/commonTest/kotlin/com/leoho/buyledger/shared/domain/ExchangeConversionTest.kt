package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.time.Instant

/** 匯率換算的單元測試；報價使用的案例由 `quote-pricing` 對照檔驗證 */
class ExchangeConversionTest {

    /** 日圓的幣別代碼 */
    private val jpy = CurrencyCode("JPY")

    /** 美元的幣別代碼 */
    private val usd = CurrencyCode("USD")

    /** 驗證 475 日圓以 4.75 換算剛好是 100 元；乘上倒數會得到 99.99… */
    @Test
    fun twdAmount_除得盡的匯率_得到精確的整數() {
        // Given
        val snapshot = makeSnapshot(base = CurrencyCode.TWD, rates = mapOf(jpy to decimal("4.75")))

        // When
        val amount = snapshot.twdAmount(decimal("475"), jpy)

        // Then
        assertEquals(decimal("100"), amount)
    }

    /** 驗證匯率以來源幣別為基準時直接相乘，新台幣不需要換算 */
    @Test
    fun twdAmount_以來源幣別為基準與新台幣_相乘或原樣回傳() {
        // Given
        val snapshot = makeSnapshot(base = usd, rates = mapOf(CurrencyCode.TWD to decimal("32.45")))

        // When
        val amounts = listOf(usd, CurrencyCode.TWD).map { snapshot.twdAmount(decimal("2"), it) }

        // Then
        assertEquals(listOf(decimal("64.9"), decimal("2")), amounts)
    }

    /** 驗證沒有這個幣別、匯率是 0，或兩邊都不是新台幣時無法換算 */
    @Test
    fun twdAmount_沒有可用的匯率_沒有結果() {
        // Given
        val twdBased = makeSnapshot(base = CurrencyCode.TWD, rates = mapOf(jpy to BigDecimal.ZERO))
        val usdBased = makeSnapshot(base = usd, rates = mapOf(jpy to decimal("150"), CurrencyCode.TWD to decimal("32")))

        // When / Then
        assertNull(twdBased.twdAmount(decimal("475"), jpy))
        assertNull(twdBased.twdAmount(decimal("475"), usd))
        assertNull(usdBased.twdAmount(decimal("475"), jpy))
    }

    // spectra-scenario: quote-pricing-formula / The exchange rate screen converts like the quote
    /** 驗證 33 日圓以 4.4 換算剛好是 7.5 元 */
    @Test
    fun twdAmount_三十三日圓以四點四換算_剛好是七點五() {
        // Given
        val snapshot = makeSnapshot(base = CurrencyCode.TWD, rates = mapOf(jpy to decimal("4.4")))

        // When
        val amount = snapshot.twdAmount(decimal("33"), jpy)

        // Then
        assertEquals(decimal("7.5"), amount)
    }

    /** 驗證除不盡的匯率往零捨去到 38 位有效數字，結果讀得回同一個值 */
    @Test
    fun twdAmount_除不盡的匯率_往零捨去到三十八位() {
        // Given
        val cases = listOf(
            Triple("100", "0.0313", "3194.888178913738019169329073482428115"),
            Triple("1", "7", "0.14285714285714285714285714285714285714"),
            Triple("2", "3", "0.66666666666666666666666666666666666666"),
            Triple("-2", "3", "-0.66666666666666666666666666666666666666"),
            Triple(
                "0.000000000000000000000000000001",
                "7",
                "0.00000000000000000000000000000014285714285714285714285714285714285714",
            ),
        )

        // When
        val amounts = cases.map { (amount, rate, _) ->
            makeSnapshot(base = CurrencyCode.TWD, rates = mapOf(jpy to decimal(rate))).twdAmount(decimal(amount), jpy)
        }

        // Then
        assertReadableAs(cases.map { it.third }, amounts)
    }

    /** 驗證以來源幣別為基準時，超過 38 位的乘積往零捨去，剛好 38 位時完整保留 */
    @Test
    fun twdAmount_乘積超過與剛好三十八位_最多保留三十八位() {
        // Given
        val cases = listOf(
            // 精確值 39 位
            Triple("9999999999.999999999", "9999999999.9999999999", "99999999999999999989"),
            Triple("-9999999999.999999999", "9999999999.9999999999", "-99999999999999999989"),
            // 精確值 43 位
            Triple("12345678901234567890.123456789", "32.4567891234567", "400701096683278985921.95789859179508876"),
            // 剛好 38 位
            Triple("999999999.9999999999", "999999999.9999999999", "999999999999999999.80000000000000000001"),
        )

        // When
        val amounts = cases.map { (amount, rate, _) ->
            makeSnapshot(base = usd, rates = mapOf(CurrencyCode.TWD to decimal(rate))).twdAmount(decimal(amount), usd)
        }

        // Then
        assertReadableAs(cases.map { it.third }, amounts)
    }

    /** 驗證換算結果的整數部分超過 38 位時沒有結果 */
    @Test
    fun twdAmount_整數部分超過三十八位_沒有結果() {
        // Given
        val snapshot = makeSnapshot(base = CurrencyCode.TWD, rates = mapOf(jpy to decimal("0.001")))

        // When
        val amount = snapshot.twdAmount(decimal("1" + "0".repeat(37)), jpy)

        // Then
        assertNull(amount)
    }

    /**
     * 比對每個換算結果的正規化字串，並確認讀回的是同一個值
     *
     * @param expectedTexts 期望的正規化字串
     * @param amounts 換算結果，順序和 [expectedTexts] 相同
     */
    private fun assertReadableAs(expectedTexts: List<String>, amounts: List<BigDecimal?>) {
        val texts = amounts.map { CanonicalDecimal.format(assertNotNull(it)) }
        assertEquals(expectedTexts, texts)
        assertEquals(amounts, texts.map(CanonicalDecimal::parse))
    }

    /**
     * 測試用的匯率快照
     *
     * @param base 基準幣別
     * @param rates 1 單位基準幣別可換的各幣別數值
     * @return 日期是紀元零點的 [FxRateSnapshot]
     */
    private fun makeSnapshot(base: CurrencyCode, rates: Map<CurrencyCode, BigDecimal>) =
        FxRateSnapshot(date = Instant.fromEpochMilliseconds(0), base = base, rates = rates)
}
