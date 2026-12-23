package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeRounding
import kotlin.test.Test
import kotlin.test.assertEquals

/** 費用項目值的合法範圍，以及擋住計算方式修改與合併的訂單來源 */
class FeeItemRulesTest {

    /** 修改前的平台手續費：比例、收款、無條件進位 */
    private val platformFee = makeFeeItemInfo(
        name = "平台手續費",
        rounding = FeeRounding.ROUND_UP,
        defaultValue = decimal("0.05"),
    )

    /** 驗證名稱與數值同時不合法時，仍優先回報空白名稱 */
    @Test
    fun violation_名稱與數值都不合法_優先回傳空白名稱() {
        // Given
        val feeItems = listOf(FeeCalculation.RATE, FeeCalculation.FIXED_AMOUNT)
            .map { makeFeeItemInfo(" \n ", calculation = it, defaultValue = decimal("-1")) }

        // When
        val violations = feeItems.map { it.violation() }

        // Then
        assertEquals(List(2) { FeeItemViolation.EMPTY_NAME }, violations)
    }

    /** 驗證名稱不可空白，比例限 0 到 1，固定金額不得為負 */
    @Test
    fun violation_名稱與值依計算方式檢查_回傳第一個違規或null() {
        // Given
        val rate = FeeCalculation.RATE
        val fixed = FeeCalculation.FIXED_AMOUNT
        val examples = listOf(
            makeFeeItemInfo("刷卡手續費", rate, defaultValue = decimal("0")) to null,
            makeFeeItemInfo("刷卡手續費", rate, defaultValue = decimal("1")) to null,
            makeFeeItemInfo("刷卡手續費", rate, defaultValue = decimal("0.015")) to null,
            makeFeeItemInfo("包材費", fixed, defaultValue = decimal("0")) to null,
            makeFeeItemInfo("包材費", fixed, defaultValue = decimal("30")) to null,
            makeFeeItemInfo("", fixed, defaultValue = decimal("30")) to FeeItemViolation.EMPTY_NAME,
            makeFeeItemInfo(" \n ", rate, defaultValue = decimal("0")) to FeeItemViolation.EMPTY_NAME,
            makeFeeItemInfo("刷卡手續費", rate, defaultValue = decimal("1.2")) to FeeItemViolation.RATE_OUT_OF_RANGE,
            makeFeeItemInfo("刷卡手續費", rate, defaultValue = decimal("-0.01")) to
                FeeItemViolation.RATE_OUT_OF_RANGE,
            makeFeeItemInfo("包材費", fixed, defaultValue = decimal("-1")) to FeeItemViolation.NEGATIVE_FIXED_AMOUNT,
        )

        // When
        val violations = examples.map { (feeItem, _) -> feeItem.violation() }

        // Then
        assertEquals(examples.map { (_, expected) -> expected }, violations)
    }

    /** 驗證計算方式由比例改成固定金額時，列出以自身費用引用的訂單來源 */
    @Test
    fun orderSourcesBlockingCalculationChange_自身費用引用_列出引用的訂單來源() {
        // Given
        val edited = makeFeeItemInfo("平台手續費", FeeCalculation.FIXED_AMOUNT)
        val orderSources = listOf(
            makeOrderSource("蝦皮", fees = listOf(makeFeeValue("平台手續費"))),
            makeOrderSource("IG"),
        )

        // When
        val blocking = platformFee.orderSourcesBlockingCalculationChange(edited, orderSources, reversedCollator)

        // Then
        assertEquals(listOf("蝦皮"), blocking)
    }

    /** 驗證只有付款方式組合引用時同樣列出訂單來源，並依傳入的排序規則排序 */
    @Test
    fun orderSourcesBlockingCalculationChange_組合引用且多個來源_依名稱排序() {
        // Given
        val edited = makeFeeItemInfo("平台手續費", FeeCalculation.FIXED_AMOUNT)
        val value = makeFeeValue("平台手續費")
        val orderSources = listOf(
            makeOrderSource(
                "IG",
                acceptedPaymentMethods = listOf(AcceptedPaymentMethod("信用卡", listOf(value))),
            ),
            makeOrderSource("蝦皮", fees = listOf(value)),
        )

        // When
        val blocking = platformFee.orderSourcesBlockingCalculationChange(edited, orderSources, reversedCollator)

        // Then
        assertEquals(listOf("蝦皮", "IG"), blocking)
    }

    /** 驗證計算方式沒有改變時，即使被引用也回傳空清單 */
    @Test
    fun orderSourcesBlockingCalculationChange_算法未變_回傳空清單() {
        // Given
        val edited = makeFeeItemInfo("平台手續費", defaultValue = decimal("0.06"))
        val orderSources = listOf(makeOrderSource("蝦皮", fees = listOf(makeFeeValue("平台手續費"))))

        // When
        val blocking = platformFee.orderSourcesBlockingCalculationChange(edited, orderSources, reversedCollator)

        // Then
        assertEquals(emptyList(), blocking)
    }

    /** 驗證計算方式改變但沒有訂單來源引用時回傳空清單 */
    @Test
    fun orderSourcesBlockingCalculationChange_沒有來源引用_回傳空清單() {
        // Given
        val edited = makeFeeItemInfo("平台手續費", FeeCalculation.FIXED_AMOUNT)
        val orderSources = listOf(makeOrderSource("蝦皮", fees = listOf(makeFeeValue("金流手續費"))))

        // When
        val blocking = platformFee.orderSourcesBlockingCalculationChange(edited, orderSources, reversedCollator)

        // Then
        assertEquals(emptyList(), blocking)
    }

    /** 驗證引用名稱和費用項目只有寫法不同時，自身費用與組合都算引用 */
    @Test
    fun orderSourcesBlockingCalculationChange_引用名稱是另一種寫法_列出引用的訂單來源() {
        // Given
        val original = makeFeeItemInfo(COMPOSED_NAME)
        val edited = makeFeeItemInfo(COMPOSED_NAME, FeeCalculation.FIXED_AMOUNT)
        val value = makeFeeValue(DECOMPOSED_NAME)
        val orderSources = listOf(
            makeOrderSource("蝦皮", fees = listOf(value)),
            makeOrderSource(
                "IG",
                acceptedPaymentMethods = listOf(AcceptedPaymentMethod("信用卡", listOf(value))),
            ),
        )

        // When
        val blocking = original.orderSourcesBlockingCalculationChange(edited, orderSources, reversedCollator)

        // Then
        assertEquals(listOf("蝦皮", "IG"), blocking)
    }

    /** 驗證被改名那筆被引用、送出的計算方式與已存的不同時，列出引用被改名那筆的訂單來源 */
    @Test
    fun mergeBlockers_被改名那筆被引用且送出算法不同於已存_列出引用的訂單來源() {
        // Given
        val original = makeFeeItemInfo("平台費")
        val edited = makeFeeItemInfo("平台手續費", FeeCalculation.FIXED_AMOUNT)
        val existing = makeFeeItemInfo("平台手續費", FeeCalculation.FIXED_AMOUNT)
        val orderSources = listOf(makeOrderSource("蝦皮", fees = listOf(makeFeeValue("平台費"))))

        // When
        val blockers = original.mergeBlockers(edited, existing, orderSources, reversedCollator)

        // Then
        assertEquals(listOf("蝦皮"), blockers)
    }

    /** 驗證只有既有名稱那筆被引用，且送出的計算方式與它不同時，列出引用既有名稱的訂單來源 */
    @Test
    fun mergeBlockers_既有名稱被引用且送出算法與它不同_列出引用的訂單來源() {
        // Given
        val original = makeFeeItemInfo("平台費")
        val edited = makeFeeItemInfo("平台手續費", FeeCalculation.FIXED_AMOUNT)
        val existing = makeFeeItemInfo("平台手續費")
        val orderSources = listOf(
            makeOrderSource(
                "IG",
                acceptedPaymentMethods = listOf(
                    AcceptedPaymentMethod("信用卡", listOf(makeFeeValue("平台手續費"))),
                ),
            ),
        )

        // When
        val blockers = original.mergeBlockers(edited, existing, orderSources, reversedCollator)

        // Then
        assertEquals(listOf("IG"), blockers)
    }

    /** 驗證被改名那筆被引用、送出的算法沒變但與既有名稱那筆不同時，列出引用被改名那筆的訂單來源 */
    @Test
    fun mergeBlockers_被改名那筆被引用且兩邊算法不同_列出引用被改名那筆的訂單來源() {
        // Given
        val original = makeFeeItemInfo("平台費", FeeCalculation.FIXED_AMOUNT)
        val edited = makeFeeItemInfo("平台手續費", FeeCalculation.FIXED_AMOUNT)
        val existing = makeFeeItemInfo("平台手續費")
        val orderSources = listOf(makeOrderSource("蝦皮", fees = listOf(makeFeeValue("平台費", "30"))))

        // When
        val blockers = original.mergeBlockers(edited, existing, orderSources, reversedCollator)

        // Then
        assertEquals(listOf("蝦皮"), blockers)
    }

    /** 驗證兩邊都被引用且算法不同時，列出兩邊引用的全部訂單來源，不重複並依名稱排序 */
    @Test
    fun mergeBlockers_兩邊都被引用且算法不同_列出全部引用者且不重複() {
        // Given
        val original = makeFeeItemInfo("平台費", FeeCalculation.FIXED_AMOUNT)
        val edited = makeFeeItemInfo("平台手續費", FeeCalculation.FIXED_AMOUNT)
        val existing = makeFeeItemInfo("平台手續費")
        val orderSources = listOf(
            makeOrderSource("IG", fees = listOf(makeFeeValue("平台手續費"))),
            makeOrderSource(
                "蝦皮",
                fees = listOf(makeFeeValue("平台費", "30")),
                acceptedPaymentMethods = listOf(
                    AcceptedPaymentMethod("信用卡", listOf(makeFeeValue("平台手續費"))),
                ),
            ),
        )

        // When
        val blockers = original.mergeBlockers(edited, existing, orderSources, reversedCollator)

        // Then
        assertEquals(listOf("蝦皮", "IG"), blockers)
    }

    /** 驗證三筆費用項目的算法都相同時，即使被引用也可以合併 */
    @Test
    fun mergeBlockers_算法都相同_回傳空清單() {
        // Given
        val original = makeFeeItemInfo("平台費")
        val edited = makeFeeItemInfo("平台手續費")
        val existing = makeFeeItemInfo("平台手續費")
        val orderSources = listOf(makeOrderSource("蝦皮", fees = listOf(makeFeeValue("平台手續費"))))

        // When
        val blockers = original.mergeBlockers(edited, existing, orderSources, reversedCollator)

        // Then
        assertEquals(emptyList(), blockers)
    }

    /** 驗證兩邊算法不同但都沒有被引用時可以合併 */
    @Test
    fun mergeBlockers_算法不同但沒有被引用_回傳空清單() {
        // Given
        val original = makeFeeItemInfo("平台費", FeeCalculation.FIXED_AMOUNT)
        val edited = makeFeeItemInfo("平台手續費", FeeCalculation.FIXED_AMOUNT)
        val existing = makeFeeItemInfo("平台手續費")
        val orderSources = listOf(makeOrderSource("蝦皮"))

        // When
        val blockers = original.mergeBlockers(edited, existing, orderSources, reversedCollator)

        // Then
        assertEquals(emptyList(), blockers)
    }

    /** 驗證引用名稱和既有名稱只有寫法不同時，照樣擋住合併 */
    @Test
    fun mergeBlockers_引用既有名稱的另一種寫法_列出引用的訂單來源() {
        // Given
        val original = makeFeeItemInfo("平台費", FeeCalculation.FIXED_AMOUNT)
        val edited = makeFeeItemInfo(COMPOSED_NAME, FeeCalculation.FIXED_AMOUNT)
        val existing = makeFeeItemInfo(COMPOSED_NAME)
        val orderSources = listOf(makeOrderSource("蝦皮", fees = listOf(makeFeeValue(DECOMPOSED_NAME))))

        // When
        val blockers = original.mergeBlockers(edited, existing, orderSources, reversedCollator)

        // Then
        assertEquals(listOf("蝦皮"), blockers)
    }

    /** 驗證兩個引用者的名稱只有寫法不同時只列一次，留下清單中的第一個寫法 */
    @Test
    fun mergeBlockers_兩個訂單來源名稱只差寫法_只列第一個() {
        // Given
        val original = makeFeeItemInfo("平台費", FeeCalculation.FIXED_AMOUNT)
        val edited = makeFeeItemInfo("平台手續費", FeeCalculation.FIXED_AMOUNT)
        val existing = makeFeeItemInfo("平台手續費")
        val fees = listOf(makeFeeValue("平台手續費"))
        val orderSources = listOf(
            makeOrderSource(DECOMPOSED_NAME, fees = fees),
            makeOrderSource(COMPOSED_NAME, fees = fees),
        )

        // When
        val blockers = original.mergeBlockers(edited, existing, orderSources, reversedCollator)

        // Then
        assertEquals(listOf(DECOMPOSED_NAME), blockers)
    }
}
