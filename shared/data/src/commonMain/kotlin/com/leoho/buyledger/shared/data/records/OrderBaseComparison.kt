package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.data.RawOrder
import com.leoho.buyledger.shared.data.toRawOrder
import kotlin.time.Duration
import kotlin.time.Instant

/**
 * 比對資料庫的訂單和呼叫端編輯前讀到的內容，兩者不同代表訂單已經在別處改過
 *
 * @param dateTolerance 日期相差在這個範圍內視為相同；平台的日期換算會有誤差時才大於 0
 */
internal class OrderBaseComparison(dateTolerance: Duration) {

    /** 視為相同的日期最多相差多少毫秒 */
    private val toleranceMillis = dateTolerance.inWholeMilliseconds

    /**
     * 檢查訂單是否還是呼叫端讀到的內容
     *
     * 不比對照片，讀取訂單時不帶照片；商品識別碼不分大小寫，兩個平台產生的寫法不同
     *
     * @param stored 資料庫目前的訂單
     * @param base 呼叫端編輯前讀到的訂單
     * @return 照片以外的內容都相同時為 `true`
     */
    fun isUnchanged(stored: LedgerOrder, base: LedgerOrder): Boolean =
        isSameDate(stored.date, base.date) && stored.comparableContent() == base.comparableContent()

    /**
     * 使用者沒有改的日期與商品識別碼沿用資料庫的寫法，原樣存回時內容才不會變
     *
     * @param order 要寫入的訂單
     * @param stored 資料庫目前的訂單
     * @return 可以取代 [stored] 的訂單
     */
    fun preservingStoredForm(order: LedgerOrder, stored: LedgerOrder): LedgerOrder {
        val storedItemIds = stored.items.associate { it.id.uppercase() to it.id }
        return order.copy(
            date = if (isSameDate(order.date, stored.date)) stored.date else order.date,
            items = order.items.map { it.copy(id = storedItemIds[it.id.uppercase()] ?: it.id) },
        )
    }

    /**
     * 比對兩個日期
     *
     * @param first 其中一個日期
     * @param second 另一個日期
     * @return 相差在容許的範圍內時為 `true`
     */
    private fun isSameDate(first: Instant, second: Instant): Boolean =
        (first - second).absoluteValue.inWholeMilliseconds <= toleranceMillis

    /**
     * 轉成可以直接比較的內容，數值不同的寫法會變成相同
     *
     * @return 除了日期與照片以外的內容；日期另外比對
     */
    private fun LedgerOrder.comparableContent(): RawOrder = toRawOrder().run {
        copy(dateEpochMillis = 0, items = items.map { it.copy(id = it.id.uppercase()) })
    }
}
