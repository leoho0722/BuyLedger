@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.parity.NaturalAsciiCollator
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Clock

/** [LookupLedger] 的測試，使用暫存目錄裡的真實資料庫檔案，名稱排序使用 `NaturalAsciiCollator` */
class LookupLedgerTest {

    /** 每個測試各自的暫存目錄，資料庫與照片都在裡面 */
    private val temporary = TemporaryLedger()

    /** 共用資料庫連線的擁有者，使用檔案驅動與系統時鐘 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 被測試的主檔讀取 */
    private val lookups = makeLookupLedger(makeLookupRepository(handle, NaturalAsciiCollator()))

    /** 沒有任何項目的主檔，讀取失敗時的內容 */
    private val emptyCatalog = RawLookupCatalog(emptyList(), emptyList(), emptyList(), emptyList(), emptyList())

    /** 關閉資料庫連線並刪除暫存目錄 */
    @AfterTest
    fun deleteFiles() = runBlocking {
        handle.close()
        temporary.delete()
    }

    /** 驗證五種主檔讀出的每個欄位都和寫入的相同，名稱中的數字依大小排序 */
    @Test
    fun fetchCatalog_五種主檔都有內容_讀出寫入的內容並依名稱排序() = runTest {
        // Given
        handle.create(temporary.location)
        val cardlessMethod = RawPaymentMethod("cardless", isCardless = true, isBankTransfer = false)
        val source = RawOrderSource(
            name = "shop",
            fees = listOf(RawFeeValue("Fee 1", "0.015")),
            acceptedPaymentMethods = listOf(
                RawAcceptedPaymentMethod("cardless", listOf(RawFeeValue("Fee 2", "10"))),
            ),
        )
        val feeItems = listOf(rawFeeItem("Fee 1"), rawFeeItem("Fee 2", "10", "fixedAmount"))
        handle
            .write { database ->
                val records = LookupRecords(database)
                listOf("Item 10", "Item 2").forEach(records::insertCategory)
                records.insert(
                    PaymentMethodInfo("cardless", PaymentMethodFlags(isCardless = true, isBankTransfer = false)),
                )
                records.insertReconciliationStatus("done")
                feeItems.forEach { records.insert(it.toFeeItemInfo().valueOrFail()) }
                records.insert(source.toOrderSourceInfo().valueOrFail())
            }.valueOrFail()

        // When
        val result = lookups.fetchCatalog()

        // Then
        val expected = RawLookupCatalog(
            categories = listOf("Item 2", "Item 10"),
            paymentMethods = listOf(cardlessMethod),
            orderSources = listOf(source),
            reconciliationStatuses = listOf("done"),
            feeItems = feeItems,
        )
        assertEquals(RawCatalogRead(expected, emptyList()), result)
    }

    /** 驗證訂單數只計入使用該付款方式的訂單 */
    @Test
    fun countOrders_部分訂單使用這個付款方式_只計入這些訂單() = runTest {
        // Given
        handle.create(temporary.location)
        handle
            .write { database ->
                val orders = OrderRecords(database)
                listOf("A2" to "cardless", "A1" to "cardless", "A3" to "other").forEach { (id, paymentMethod) ->
                    orders.insert(makeOrder(id).copy(paymentMethod = paymentMethod))
                }
            }.valueOrFail()

        // When
        val count = lookups.countOrders("cardless")

        // Then
        assertEquals(OrderCountResult.Counted(2), count)
    }

    /** 驗證資料庫關閉後讀取主檔，五種主檔都回報資料庫無法使用，回傳的主檔沒有任何項目 */
    @Test
    fun fetchCatalog_資料庫已關閉_五種都列為失敗() = runTest {
        // Given
        handle.create(temporary.location)
        handle.close()

        // When
        val result = lookups.fetchCatalog()

        // Then
        val failure =
            LedgerFailure("", "", "", "databaseUnavailable")
        val failures = listOf(
            RawCatalogFailure(LookupCatalogKind.ORDER_SOURCE, failure),
            RawCatalogFailure(LookupCatalogKind.CATEGORY, failure),
            RawCatalogFailure(LookupCatalogKind.PAYMENT_METHOD, failure),
            RawCatalogFailure(LookupCatalogKind.RECONCILIATION_STATUS, failure),
            RawCatalogFailure(LookupCatalogKind.FEE_ITEM, failure),
        )
        assertEquals(RawCatalogRead(emptyCatalog, failures), result)
    }

    /** 驗證資料庫關閉後，計算訂單數回報資料庫無法使用 */
    @Test
    fun countOrders_資料庫已關閉_回報資料庫無法使用() = runTest {
        // Given
        handle.create(temporary.location)
        handle.close()

        // When
        val count = lookups.countOrders("cardless")

        // Then
        val failure =
            LedgerFailure("", "", "", "databaseUnavailable")
        assertEquals(OrderCountResult.Failed(failure), count)
    }

    /**
     * 建立測試用的費用項目
     *
     * @param name 費用項目名稱
     * @param defaultValue 預設值；比例存小數，固定金額存新台幣金額
     * @param calculation 計算方式的保存值，`rate` 或 `fixedAmount`
     * @return 比例基準是收款金額、尾數無條件進位，而且新訂單會自動帶入的 [RawFeeItem]
     */
    private fun rawFeeItem(
        name: String,
        defaultValue: String = "0.05",
        calculation: String = "rate",
    ) = RawFeeItem(
        name = name,
        calculation = calculation,
        rateBase = "chargedAmount",
        rounding = "roundUp",
        defaultValue = defaultValue,
        appliesToNewOrders = true,
    )
}
