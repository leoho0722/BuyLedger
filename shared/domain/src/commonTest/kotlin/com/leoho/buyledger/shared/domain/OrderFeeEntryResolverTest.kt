package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import kotlin.test.Test
import kotlin.test.assertEquals

/** 帶入費用時比對名稱的單元測試；其他規則由 `fee-entry-resolution` 對照檔驗證 */
class OrderFeeEntryResolverTest {

    /** 依 `String.compareTo` 比較名稱的排序規則 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 費用項目主檔，名稱用組合寫法 */
    private val feeItems = listOf(makeFeeItem(COMPOSED_NAME))

    /** 訂單來源主檔，來源與付款方式的名稱用組合寫法，付款方式帶入的費用名稱用分解寫法 */
    private val orderSources = listOf(
        OrderSourceInfo(
            name = COMPOSED_NAME,
            fees = emptyList(),
            acceptedPaymentMethods = listOf(
                AcceptedPaymentMethod(COMPOSED_NAME, listOf(FeeItemValue(DECOMPOSED_NAME, decimal("20")))),
            ),
        ),
    )

    /** 驗證選擇的來源、目前的付款方式與費用名稱只有寫法不同時，照樣保留付款方式，並取代原本的同名費用 */
    @Test
    fun selectingOrderSource_名稱的兩種寫法_保留付款方式並取代費用() {
        // When
        val resolution = OrderFeeEntryResolver.selectingOrderSource(
            orderSourceName = DECOMPOSED_NAME,
            entries = listOf(makeEntry(COMPOSED_NAME, decimal("5"), FeeEntryOrigin.OTHER)),
            paymentMethod = DECOMPOSED_NAME,
            feeItems = feeItems,
            orderSources = orderSources,
        )

        // Then
        val expected = OrderFeeEntryResolution(
            entries = listOf(makeEntry(COMPOSED_NAME, decimal("20"), FeeEntryOrigin.PAYMENT_METHOD)),
            paymentMethod = DECOMPOSED_NAME,
        )
        assertEquals(expected, resolution)
    }

    /** 驗證選擇的付款方式與訂單來源只有寫法不同時，照樣帶入這個組合的費用 */
    @Test
    fun selectingPaymentMethod_名稱的兩種寫法_帶入費用() {
        // When
        val entries = OrderFeeEntryResolver.selectingPaymentMethod(
            paymentMethodName = DECOMPOSED_NAME,
            entries = emptyList(),
            orderSource = DECOMPOSED_NAME,
            feeItems = feeItems,
            orderSources = orderSources,
        )

        // Then
        assertEquals(listOf(makeEntry(COMPOSED_NAME, decimal("20"), FeeEntryOrigin.PAYMENT_METHOD)), entries)
    }

    /** 驗證已經有同名費用時不再列出也不重複加入，名稱只有寫法不同也一樣 */
    @Test
    fun addingFeeItem_已有另一種寫法的費用_不重複加入() {
        // Given
        val entries = listOf(makeEntry(DECOMPOSED_NAME, decimal("5"), FeeEntryOrigin.OTHER))

        // When
        val addable = OrderFeeEntryResolver.addableFeeItems(feeItems, entries, collator)
        val added = OrderFeeEntryResolver.addingFeeItem(COMPOSED_NAME, entries, feeItems, collator)

        // Then
        assertEquals(emptyList(), addable)
        assertEquals(entries, added)
    }

    /** 驗證以另一種寫法加入費用項目時，找得到主檔的項目 */
    @Test
    fun addingFeeItem_名稱的另一種寫法_加入主檔的項目() {
        // When
        val added = OrderFeeEntryResolver.addingFeeItem(DECOMPOSED_NAME, emptyList(), feeItems, collator)

        // Then
        assertEquals(listOf(makeEntry(COMPOSED_NAME, decimal("10"), FeeEntryOrigin.OTHER)), added)
    }

    /**
     * 測試用的費用項目
     *
     * @param name 費用項目名稱
     * @return 固定金額、預設值是 10 的費用項目
     */
    private fun makeFeeItem(name: String) = FeeItemInfo(
        name = name,
        calculation = FeeCalculation.FIXED_AMOUNT,
        rateBase = FeeRateBase.CHARGED_AMOUNT,
        rounding = FeeRounding.UNROUNDED,
        defaultValue = decimal("10"),
        appliesToNewOrders = false,
    )

    /**
     * 測試用的費用
     *
     * @param name 費用名稱
     * @param value 費用金額，新台幣
     * @param origin 費用來源
     * @return 固定金額、不處理尾數的費用
     */
    private fun makeEntry(
        name: String,
        value: BigDecimal,
        origin: FeeEntryOrigin,
    ) = OrderFeeEntry(
        name = name,
        calculation = FeeCalculation.FIXED_AMOUNT,
        rateBase = FeeRateBase.CHARGED_AMOUNT,
        rounding = FeeRounding.UNROUNDED,
        value = value,
        origin = origin,
    )
}
