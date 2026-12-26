package com.leoho.buyledger.shared.presentation.orderdetail

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.OrderCreationOutcome
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.OrderMergeOutcome
import com.leoho.buyledger.shared.data.OrderSaveOutcome
import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.SeenOrder

/**
 * 合併、訂單詳情與開團詳情使用的訂單操作替身：依呼叫順序記下函式與參數，結果由測試決定
 *
 * 狀態變更、收款狀態變更與刪除成功時會改 [stored]，其他寫入不在這些畫面使用
 */
internal class FakeOrderEdits : OrderEdits {

    /** 依順序記下的呼叫，每一筆是函式名稱與參數 */
    val calls = mutableListOf<List<Any>>()

    /** 目前保存的訂單與照片 */
    val stored = mutableMapOf<String, OrderSnapshot>()

    /** 每次呼叫返回之前執行，測試用它讓操作停在途中 */
    var beforeReturn: suspend () -> Unit = {}

    /** 讀取單筆訂單的失敗；`null` 時成功 */
    var fetchFailure: PersistenceFailure? = null

    /** 狀態與收款狀態變更的結果；`null` 時成功並回傳更新後的訂單 */
    var updateResult: PersistenceResult<OrderUpdateOutcome>? = null

    /** 刪除的結果 */
    var removeResult: PersistenceResult<Unit> = PersistenceResult.Success(Unit)

    /**
     * 保存訂單，照片清單由 [OrderSnapshot] 帶入
     *
     * @param snapshots 要保存的內容
     */
    fun store(vararg snapshots: OrderSnapshot) {
        snapshots.forEach { stored[it.order.id] = it }
    }

    /**
     * 保存沒有照片的訂單
     *
     * @param orders 要保存的訂單
     */
    fun storeOrders(vararg orders: LedgerOrder) {
        orders.forEach { stored[it.id] = OrderSnapshot(it, emptyList()) }
    }

    /**
     * 讀取保存的訂單
     *
     * @param orderId 訂單編號
     * @return [fetchFailure] 或保存的內容
     */
    override suspend fun fetchCurrentOrder(orderId: String): PersistenceResult<OrderSnapshot?> {
        record("fetchCurrentOrder", orderId)
        return fetchFailure?.let { PersistenceResult.Failure(it) } ?: PersistenceResult.Success(stored[orderId])
    }

    /**
     * 這兩個畫面不新增訂單
     *
     * @param input 要寫入的內容
     * @return 不會返回
     */
    override suspend fun createOrder(input: OrderInput): PersistenceResult<OrderCreationOutcome> = unused()

    /**
     * 這兩個畫面不儲存訂單
     *
     * @param input 要寫入的內容
     * @param base 編輯前的訂單
     * @return 不會返回
     */
    override suspend fun saveOrder(input: OrderInput, base: LedgerOrder): PersistenceResult<OrderSaveOutcome> =
        unused()

    /**
     * 這兩個畫面不儲存照片
     *
     * @param input 要寫入的內容
     * @param base 編輯前的訂單
     * @param basePhotoHashes 編輯前的照片雜湊
     * @return 不會返回
     */
    override suspend fun saveOrderPersistingPhotos(
        input: OrderInput,
        base: LedgerOrder,
        basePhotoHashes: List<String>,
    ): PersistenceResult<OrderSaveOutcome> = unused()

    /**
     * 測試指定的結果，沒有指定時改保存的狀態
     *
     * @param orders 要更新的訂單與看到的狀態
     * @param status 新的狀態
     * @return [updateResult] 或更新後的訂單
     */
    override suspend fun updateStatus(
        orders: List<SeenOrder>,
        status: OrderStatus,
    ): PersistenceResult<OrderUpdateOutcome> {
        record("updateStatus", orders, status)
        updateResult?.let { return it }
        val updated = orders.mapNotNull { seen ->
            stored[seen.orderId]?.let { snapshot ->
                val order = snapshot.order.copy(status = status)
                stored[seen.orderId] = snapshot.copy(order = order)
                order
            }
        }
        return PersistenceResult.Success(OrderUpdateOutcome.Updated(updated))
    }

    /**
     * 測試指定的結果，沒有指定時改保存的收款狀態
     *
     * @param order 要更新的訂單與看到的狀態
     * @param receiptStatus 新的收款狀態
     * @return [updateResult] 或更新後的訂單
     */
    override suspend fun updateReceiptStatus(
        order: SeenOrder,
        receiptStatus: PaymentReceiptStatus,
    ): PersistenceResult<OrderUpdateOutcome> {
        record("updateReceiptStatus", order, receiptStatus)
        updateResult?.let { return it }
        val snapshot = stored[order.orderId]
            ?: return PersistenceResult.Success(OrderUpdateOutcome.Updated(emptyList()))
        val updated = snapshot.order.copy(paymentReceiptStatus = receiptStatus)
        stored[order.orderId] = snapshot.copy(order = updated)
        return PersistenceResult.Success(OrderUpdateOutcome.Updated(listOf(updated)))
    }

    /**
     * 測試指定的結果，成功時移除保存的訂單
     *
     * @param orderId 訂單編號
     * @return [removeResult]
     */
    override suspend fun removeOrder(orderId: String): PersistenceResult<Unit> {
        record("removeOrder", orderId)
        if (removeResult is PersistenceResult.Success) stored.remove(orderId)
        return removeResult
    }

    /**
     * 合併畫面不寫入
     *
     * @param newOrder 合併後的訂單
     * @param sources 來源訂單
     * @return 不會返回
     */
    override suspend fun mergeOrders(
        newOrder: OrderInput,
        sources: List<LedgerOrder>,
    ): PersistenceResult<OrderMergeOutcome> = unused()

    /**
     * 記下一次呼叫並等到測試放行
     *
     * @param values 函式名稱與參數
     */
    private suspend fun record(vararg values: Any) {
        calls.add(values.toList())
        beforeReturn()
    }

    /**
     * 呼叫到這些畫面不使用的操作
     *
     * @throws UnsupportedOperationException 一律丟出
     */
    private fun unused(): Nothing = throw UnsupportedOperationException("合併、訂單詳情與開團詳情不使用這個操作")
}
