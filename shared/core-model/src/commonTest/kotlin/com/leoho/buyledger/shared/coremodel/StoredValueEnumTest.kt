package com.leoho.buyledger.shared.coremodel

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs

/** 列舉保存值的單元測試 */
class StoredValueEnumTest {

    /** 驗證每個列舉的保存值和 Swift 的 raw value 相同；改動會讓既有資料讀不回來 */
    @Test
    fun storedValue_每個列舉_和Swift相同() {
        val orderStatuses = listOf(
            "quoting", "confirmed", "purchased", "shipping", "partiallyArrived",
            "arrived", "delivered", "pickedUp", "cancelled", "merged",
        )
        assertEquals(orderStatuses, OrderStatus.entries.map { it.storedValue })
        assertEquals(listOf("ongoing", "closed"), CampaignStatus.entries.map { it.storedValue })
        assertEquals(listOf("pending", "received"), PaymentReceiptStatus.entries.map { it.storedValue })
        assertEquals(listOf("new", "regular", "vip"), CustomerTier.entries.map { it.storedValue })
        assertEquals(listOf("fixedAmount", "rate"), FeeCalculation.entries.map { it.storedValue })
        assertEquals(listOf("foreignCardPayment", "chargedAmount"), FeeRateBase.entries.map { it.storedValue })
        assertEquals(
            listOf("unrounded", "roundUp", "roundHalfUp", "roundDown"),
            FeeRounding.entries.map { it.storedValue },
        )
        assertEquals(listOf("orderSource", "paymentMethod", "other"), FeeEntryOrigin.entries.map { it.storedValue })
    }

    /** 驗證每個列舉的保存值都能讀回同一個列舉值 */
    @Test
    fun enumFromStoredValue_每個保存值_讀回同一個列舉值() {
        assertRoundTrip<OrderStatus>()
        assertRoundTrip<CampaignStatus>()
        assertRoundTrip<PaymentReceiptStatus>()
        assertRoundTrip<CustomerTier>()
        assertRoundTrip<FeeCalculation>()
        assertRoundTrip<FeeRateBase>()
        assertRoundTrip<FeeRounding>()
        assertRoundTrip<FeeEntryOrigin>()
    }

    // spectra-scenario: kmp-shared-module / Parsing an unknown order status
    /** 驗證不認得的保存值會失敗，並指出是哪個列舉的哪個值 */
    @Test
    fun enumFromStoredValue_不認得的保存值_回傳失敗並指出內容() {
        // When
        val result = enumFromStoredValue<OrderStatus>("archived")

        // Then
        val failure = assertIs<UnknownStoredValueException>(result.exceptionOrNull())
        assertEquals("OrderStatus" to "archived", failure.typeName to failure.storedValue)
    }

    /**
     * 確認 [T] 的每個值都能由保存值讀回
     *
     * @param T 要檢查的列舉型別
     */
    private inline fun <reified T> assertRoundTrip() where T : Enum<T>, T : StoredValueEnum {
        for (entry in kotlin.enums.enumEntries<T>()) {
            assertEquals(entry, enumFromStoredValue<T>(entry.storedValue).getOrThrow())
        }
    }
}
