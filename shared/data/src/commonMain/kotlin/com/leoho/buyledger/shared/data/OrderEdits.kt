package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.coremodel.PhotoRef

/**
 * 畫面修改訂單時使用的操作：取得編輯的基底，以及寫入
 *
 * 顯示用的內容由 [LedgerQueries] 訂閱；訂閱收到的內容可能比剛完成的寫入舊，不能當編輯的基底
 */
public interface OrderEdits {

    /**
     * 讀取一筆訂單與它的照片清單，排在先前送出的寫入之後；[ExclusiveWork] 內不可以呼叫，會永遠等不到
     *
     * @param orderId 訂單編號
     * @return 目前的內容；訂單已經不存在時為 `null`
     */
    public suspend fun fetchCurrentOrder(orderId: String): PersistenceResult<OrderSnapshot?>

    /**
     * 新增一筆訂單
     *
     * @param input 要寫入的訂單與照片
     * @return 新增的結果；編號已被使用時不寫入
     */
    public suspend fun createOrder(input: OrderInput): PersistenceResult<OrderCreationOutcome>

    /**
     * 更新一筆訂單，照片維持不變
     *
     * @param input 要寫入的訂單，照片是目前保存的清單
     * @param base 編輯前讀到的訂單
     * @return 已儲存，或訂單已經在別處改過
     */
    public suspend fun saveOrder(input: OrderInput, base: LedgerOrder): PersistenceResult<OrderSaveOutcome>

    /**
     * 更新一筆訂單，並以傳入的照片取代原本的照片
     *
     * @param input 要寫入的訂單與照片
     * @param base 編輯前讀到的訂單
     * @param basePhotoHashes 編輯前讀到的照片雜湊，依顯示的順序
     * @return 已儲存，或訂單、照片已經在別處改過
     */
    public suspend fun saveOrderPersistingPhotos(
        input: OrderInput,
        base: LedgerOrder,
        basePhotoHashes: List<String>,
    ): PersistenceResult<OrderSaveOutcome>

    /**
     * 只更新訂單狀態，其他內容維持資料庫目前的值
     *
     * @param orders 要更新的訂單與畫面看到的狀態；已不存在的訂單略過
     * @param status 新的狀態；不可以是 [OrderStatus.MERGED]
     * @return 更新後的訂單，或有訂單已經在別處合併
     */
    public suspend fun updateStatus(
        orders: List<SeenOrder>,
        status: OrderStatus,
    ): PersistenceResult<OrderUpdateOutcome>

    /**
     * 只更新一筆訂單的收款狀態，其他內容維持資料庫目前的值
     *
     * @param order 要更新的訂單與畫面看到的狀態
     * @param receiptStatus 新的收款狀態
     * @return 更新後的訂單，或訂單已經在別處合併
     */
    public suspend fun updateReceiptStatus(
        order: SeenOrder,
        receiptStatus: PaymentReceiptStatus,
    ): PersistenceResult<OrderUpdateOutcome>

    /**
     * 刪除訂單
     *
     * @param orderId 訂單編號
     * @return 刪除的結果；沒有這個編號時仍是成功
     */
    public suspend fun removeOrder(orderId: String): PersistenceResult<Unit>

    /**
     * 新增合併後的訂單，並把來源訂單標記為已合併
     *
     * @param newOrder 合併後的訂單與照片
     * @param sources 計算合併結果時讀到的來源訂單
     * @return 新增的結果；編號已被使用，或任何一筆來源已經改過或刪除時，全部不寫入
     */
    public suspend fun mergeOrders(
        newOrder: OrderInput,
        sources: List<LedgerOrder>,
    ): PersistenceResult<OrderMergeOutcome>
}

/**
 * 讀取當下的一筆訂單與它的照片清單
 *
 * @property order 訂單，`photos` 是空清單
 * @property photos 照片的雜湊與大小，依顯示的順序；不檢查照片檔
 */
public data class OrderSnapshot(val order: LedgerOrder, val photos: List<PhotoRef>)
