package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import kotlin.test.Test
import kotlin.test.assertEquals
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
