package com.leoho.buyledger.shared.presentation.orderedit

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

/** 一次寫入的種類與內容 */
internal sealed interface OrderWriteCall {

    /**
     * 新增訂單
     *
     * @property input 寫入的訂單與照片
     */
    data class Create(val input: OrderInput) : OrderWriteCall

    /**
     * 更新訂單，不寫照片
     *
     * @property input 寫入的訂單
     * @property base 表單開啟時的訂單
     */
    data class Save(val input: OrderInput, val base: LedgerOrder) : OrderWriteCall

    /**
     * 更新訂單與照片
     *
     * @property input 寫入的訂單與照片
     * @property base 表單開啟時的訂單
     * @property basePhotoHashes 表單開啟時的照片雜湊
     */
    data class SaveWithPhotos(
        val input: OrderInput,
        val base: LedgerOrder,
        val basePhotoHashes: List<String>,
    ) : OrderWriteCall

    /**
     * 合併訂單
     *
     * @property input 合併後的訂單與照片
     * @property sources 計算草稿時的來源訂單
     */
    data class Merge(val input: OrderInput, val sources: List<LedgerOrder>) : OrderWriteCall
}

/** 由測試決定結果的訂單操作 */
internal class FakeOrderFormEdits : OrderEdits {

    /** 依編號讀得到的訂單 */
    val snapshots = mutableMapOf<String, OrderSnapshot>()

    /** 依序收到的寫入 */
    val calls = mutableListOf<OrderWriteCall>()

    /** 讀取訂單的失敗；`null` 代表成功 */
    var readFailure: PersistenceFailure? = null

    /** 新增的結果 */
    var createResult: PersistenceResult<OrderCreationOutcome> =
        PersistenceResult.Success(OrderCreationOutcome.Created)

    /** 更新的結果，兩種更新共用 */
    var saveResult: PersistenceResult<OrderSaveOutcome> = PersistenceResult.Success(OrderSaveOutcome.Saved)

    /** 合併的結果 */
    var mergeResult: PersistenceResult<OrderMergeOutcome> = PersistenceResult.Success(OrderMergeOutcome.Created)

    /**
     * 讀取目前的訂單
     *
     * @param orderId 訂單編號
     * @return 讀到的內容或 [readFailure]
     */
    override suspend fun fetchCurrentOrder(orderId: String): PersistenceResult<OrderSnapshot?> =
        readFailure?.let { PersistenceResult.Failure(it) } ?: PersistenceResult.Success(snapshots[orderId])

    /**
     * 記錄新增
     *
     * @param input 訂單與照片
     * @return [createResult]
     */
    override suspend fun createOrder(input: OrderInput): PersistenceResult<OrderCreationOutcome> {
        calls.add(OrderWriteCall.Create(input))
        return createResult
    }

    /**
     * 記錄更新
     *
     * @param input 訂單
     * @param base 表單開啟時的訂單
     * @return [saveResult]
     */
    override suspend fun saveOrder(input: OrderInput, base: LedgerOrder): PersistenceResult<OrderSaveOutcome> {
        calls.add(OrderWriteCall.Save(input, base))
        return saveResult
    }

    /**
     * 記錄含照片的更新
     *
     * @param input 訂單與照片
     * @param base 表單開啟時的訂單
     * @param basePhotoHashes 表單開啟時的照片雜湊
     * @return [saveResult]
     */
    override suspend fun saveOrderPersistingPhotos(
        input: OrderInput,
        base: LedgerOrder,
        basePhotoHashes: List<String>,
    ): PersistenceResult<OrderSaveOutcome> {
        calls.add(OrderWriteCall.SaveWithPhotos(input, base, basePhotoHashes))
        return saveResult
    }

    /**
     * 訂單表單不改狀態
     *
     * @param orders 不使用
     * @param status 不使用
     * @return 不會返回
     */
    override suspend fun updateStatus(
        orders: List<SeenOrder>,
        status: OrderStatus,
    ): PersistenceResult<OrderUpdateOutcome> = error("訂單表單不改狀態")

    /**
     * 訂單表單不改收款進度
     *
     * @param order 不使用
     * @param receiptStatus 不使用
     * @return 不會返回
     */
    override suspend fun updateReceiptStatus(
        order: SeenOrder,
        receiptStatus: PaymentReceiptStatus,
    ): PersistenceResult<OrderUpdateOutcome> = error("訂單表單不改收款進度")

    /**
     * 訂單表單不刪除訂單
     *
     * @param orderId 不使用
     * @return 不會返回
     */
    override suspend fun removeOrder(orderId: String): PersistenceResult<Unit> = error("訂單表單不刪除訂單")

    /**
     * 記錄合併
     *
     * @param newOrder 合併後的訂單與照片
     * @param sources 計算草稿時的來源訂單
     * @return [mergeResult]
     */
    override suspend fun mergeOrders(
        newOrder: OrderInput,
        sources: List<LedgerOrder>,
    ): PersistenceResult<OrderMergeOutcome> {
        calls.add(OrderWriteCall.Merge(newOrder, sources))
        return mergeResult
    }
}
