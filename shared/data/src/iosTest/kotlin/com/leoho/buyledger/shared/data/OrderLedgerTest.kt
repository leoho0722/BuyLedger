@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Clock

/** [OrderLedger] 的測試，使用暫存目錄裡的真實資料庫檔案 */
class OrderLedgerTest {

    /** 每個測試各自的暫存目錄，資料庫在裡面 */
    private val temporary = TemporaryLedger()

    /** 共用資料庫連線的擁有者，使用檔案驅動與系統時鐘 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 寫入測試資料的 repository */
    private val repository = makeOrderRepository(handle)

    /** 被測試的訂單讀取 */
    private val ledger = makeOrderLedger(repository)

    /** 關閉資料庫連線並刪除暫存目錄 */
    @AfterTest
    fun deleteFiles() = runBlocking {
        handle.close()
        temporary.delete()
    }

    /** 驗證含商品與費用的訂單，讀出的每個欄位都和寫入的相同 */
    @Test
    fun fetchOrders_含商品與費用_讀出的內容逐欄位相同() = runTest {
        // Given
        handle.create(temporary.location)
        val order = rawOrder("A1").toLedgerOrder().valueOrFail()
        repository.createOrder(OrderInput(order, emptyList())).valueOrFail()

        // When
        val storedOrders = ledger.fetchOrders()

        // Then
        assertEquals(OrdersReadResult.Loaded(listOf(rawOrder("A1"))), storedOrders)
    }

    /** 驗證資料庫關閉後，讀取訂單回報資料庫無法使用 */
    @Test
    fun fetchOrders_資料庫已關閉_回報資料庫無法使用() = runTest {
        // Given
        handle.create(temporary.location)
        handle.close()

        // When
        val result = ledger.fetchOrders()

        // Then
        val failure = LedgerFailure(LedgerFailureKind.DATABASE_UNAVAILABLE, "", "", "", "databaseUnavailable")
        assertEquals(OrdersReadResult.Failed(failure), result)
    }

    /**
     * 每個欄位都有值、清單順序都不是字母順序的訂單
     *
     * @param id 訂單編號
     * @return 編號是 `id` 的訂單
     */
    private fun rawOrder(id: String) = RawOrder(
        id = id,
        customerName = "Customer",
        customerInitials = "CU",
        customerTier = "vip",
        status = "purchased",
        currency = "JPY",
        dateEpochMillis = 1_700_000_000_123,
        items = listOf(
            RawOrderItem("I2", "item 2", quantity = 2, unitPrice = "1200"),
            RawOrderItem("I1", "item 1", quantity = 3, unitPrice = "15.5"),
        ),
        itemCost = "801",
        domesticShipping = "60",
        internationalShipping = "120.5",
        foreignDomesticShipping = "30",
        chargedAmount = "1500",
        cardlessDeductionAmount = "40",
        cardlessSupplementAmount = "25",
        orderSource = "source",
        categories = listOf("category 2", "category 1"),
        paymentMethod = "method",
        notes = "notes",
        reconciliationStatus = "reconciled",
        campaignNames = listOf("campaign 2", "campaign 1"),
        paymentReceiptStatus = "received",
        mergedSourceIds = listOf("M2", "M1"),
        feeEntries = listOf(
            RawOrderFeeEntry("fee 2", "rate", "chargedAmount", "roundUp", "0.015", "orderSource"),
            RawOrderFeeEntry("fee 1", "fixedAmount", "foreignCardPayment", "roundDown", "12", "paymentMethod"),
        ),
    )
}
