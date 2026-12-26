package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.photo.PhotoFile
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.data.records.RecordValues
import kotlin.time.Duration.Companion.milliseconds

/**
 * 交給平台的訂單讀寫，每個函式呼叫 [OrderRepository] 的同名函式
 *
 * 交進來的訂單讀不懂時回傳失敗，不寫入任何資料，照片的暫存檔也還在原處
 *
 * @property repository 實際讀寫訂單的 repository
 * @param location 共用資料庫與照片的位置
 */
public class OrderLedger internal constructor(
    private val repository: OrderRepository,
    location: LedgerStorageLocation,
) {

    /** 平台放新照片暫存檔的目錄，見 [LedgerStorageLocation.photoStagingDirectory] */
    public val photoStagingDirectory: String = location.photoStagingDirectory

    /**
     * 讀取全部訂單
     *
     * @return 順序和 [OrderRepository.fetchOrders] 相同、不含照片的訂單；失敗時是 [OrdersReadResult.Failed]
     */
    public suspend fun fetchOrders(): OrdersReadResult {
        val read = repository.fetchOrders()
            .mapSuccess(PersistenceFailure::FetchFailed) { orders -> orders.map { it.toRawOrder() } }
        return when (read) {
            is PersistenceResult.Success -> OrdersReadResult.Loaded(read.value)
            is PersistenceResult.Failure -> OrdersReadResult.Failed(read.failure.toLedgerFailure())
        }
    }

    /**
     * 讀取一筆訂單的照片檔
     *
     * @param orderId 訂單編號
     * @return 依顯示順序的照片檔，沒有這筆訂單時是空清單；讀取失敗，或有任何一張照片檔不在或大小不符時是
     *     [OrderPhotosReadResult.Failed]
     */
    public suspend fun fetchOrderPhotos(orderId: String): OrderPhotosReadResult =
        repository.fetchOrderPhotos(orderId).toOrderPhotosReadResult()

    /**
     * 新增一筆訂單；編號已存在時不寫入
     *
     * @param order 要寫入的訂單與照片暫存檔
     * @return 已新增、編號已被使用，或失敗的原因
     */
    public suspend fun createOrder(order: StagedOrder): OrderCreationResult =
        order.toOrderInput().flatMapSuccess { repository.createOrder(it) }.toOrderCreationResult()

    /**
     * 更新一筆訂單，照片維持原樣；這次交出的暫存檔在寫入成功後刪除
     *
     * @param order 要寫入的訂單與照片暫存檔
     * @param base 編輯前讀到的訂單；和目前保存的內容不同時不寫入
     * @return 已儲存、訂單已經在別處改過，或失敗的原因
     */
    public suspend fun saveOrder(order: StagedOrder, base: RawOrder): OrderSaveResult =
        order.withBase(base) { input, baseOrder -> repository.saveOrder(input, baseOrder, DATE_TOLERANCE) }
            .toOrderSaveResult()

    /**
     * 更新一筆訂單，並以交出的照片取代原本的照片
     *
     * @param order 要寫入的訂單與照片暫存檔
     * @param base 編輯前讀到的訂單；和目前保存的內容不同時不寫入，照片的暫存檔也還在原處
     * @return 已儲存、訂單已經在別處改過，或失敗的原因
     */
    public suspend fun saveOrderPersistingPhotos(order: StagedOrder, base: RawOrder): OrderSaveResult =
        order.withBase(base) { input, baseOrder ->
            repository.saveOrderPersistingPhotos(input, baseOrder, DATE_TOLERANCE)
        }.toOrderSaveResult()

    /**
     * 只更新訂單狀態，其他內容維持目前保存的值
     *
     * @param orders 要更新的訂單與畫面上的狀態；已不存在的訂單略過
     * @param status 新的狀態；不可以是已合併，只有合併訂單會產生它
     * @return 更新後的訂單；有任何一筆在畫面不知情時被合併，就全部不寫入
     */
    public suspend fun updateStatus(orders: List<RawSeenOrder>, status: String): OrderUpdateResult =
        catchingFailure(PersistenceFailure::SaveFailed) {
            val newStatus = RecordValues(ORDER_ENTITY, orders.firstOrNull()?.orderId.orEmpty())
                .storedValue<OrderStatus>("status", status)
            orders.map { it.toSeenOrder() } to newStatus
        }.flatMapSuccess { (seenOrders, newStatus) -> repository.updateStatus(seenOrders, newStatus) }
            .toOrderUpdateResult()

    /**
     * 只更新一筆訂單的收款狀態，其他內容維持目前保存的值
     *
     * @param order 要更新的訂單與畫面上的狀態；已不存在時不寫入
     * @param receiptStatus 新的收款狀態
     * @return 更新後的訂單；它在畫面不知情時被合併，就不寫入
     */
    public suspend fun updateReceiptStatus(order: RawSeenOrder, receiptStatus: String): OrderUpdateResult =
        catchingFailure(PersistenceFailure::SaveFailed) {
            val newStatus = RecordValues(ORDER_ENTITY, order.orderId)
                .storedValue<PaymentReceiptStatus>("paymentReceiptStatus", receiptStatus)
            order.toSeenOrder() to newStatus
        }.flatMapSuccess { (seenOrder, newStatus) -> repository.updateReceiptStatus(seenOrder, newStatus) }
            .toOrderUpdateResult()

    /**
     * 刪除訂單；沒有這個編號時不變更資料
     *
     * @param orderId 訂單編號
     * @return 已寫入，或失敗的原因
     */
    public suspend fun removeOrder(orderId: String): LedgerWriteResult =
        repository.removeOrder(orderId).toLedgerWriteResult()

    /**
     * 新增合併後的訂單，並把來源訂單標記為已合併
     *
     * @param newOrder 合併後的訂單與照片暫存檔
     * @param sources 計算合併結果時讀到的來源訂單，略過和合併後訂單相同的編號
     * @return 已新增、編號已被使用、來源訂單已經改過，或失敗的原因
     */
    public suspend fun mergeOrders(newOrder: StagedOrder, sources: List<RawOrder>): OrderMergeResult =
        newOrder.toOrderInput().flatMapSuccess { input ->
            sources.toLedgerOrders().flatMapSuccess { repository.mergeOrders(input, it, DATE_TOLERANCE) }
        }.toOrderMergeResult()

    /** 比對基底時的容許值 */
    private companion object {

        /** iOS 的日期是浮點數，換算成毫秒時可能相差 1 毫秒 */
        val DATE_TOLERANCE = 1.milliseconds
    }
}

/**
 * 建立 [OrderLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param repository 實際讀寫訂單的 repository
 * @param location 共用資料庫與照片的位置
 * @return 新的 [OrderLedger]
 */
public fun makeOrderLedger(repository: OrderRepository, location: LedgerStorageLocation): OrderLedger =
    OrderLedger(repository, location)

/**
 * 要寫入的一筆訂單
 *
 * @property order 訂單的內容
 * @property stagedPhotoPaths 照片暫存檔的路徑，依顯示的順序；放在 [OrderLedger.photoStagingDirectory]，不可重複
 */
public data class StagedOrder(
    val order: RawOrder,
    val stagedPhotoPaths: List<String>,
)

/**
 * 畫面上的一筆訂單
 *
 * @property orderId 訂單編號
 * @property status 畫面上的狀態
 */
public data class RawSeenOrder(val orderId: String, val status: String)

/** 新增訂單的結果 */
public sealed interface OrderCreationResult {

    /** 已新增 */
    public data object Created : OrderCreationResult

    /**
     * 編號已被使用，沒有寫入任何資料，照片的暫存檔也還在原處
     *
     * @property orderId 已被使用的編號
     */
    public data class IdentifierCollision(val orderId: String) : OrderCreationResult

    /**
     * 失敗；沒有寫入任何資料
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : OrderCreationResult
}

/** 更新整筆訂單的結果 */
public sealed interface OrderSaveResult {

    /** 已儲存 */
    public data object Saved : OrderSaveResult

    /**
     * 訂單已經在別處改過，沒有寫入任何資料，照片的暫存檔也還在原處
     *
     * @property current 目前保存的訂單，不含照片；已經刪除時為 `null`
     */
    public data class Conflict(val current: RawOrder?) : OrderSaveResult

    /**
     * 失敗；沒有寫入任何資料
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : OrderSaveResult
}

/** 只更新一個欄位的結果 */
public sealed interface OrderUpdateResult {

    /**
     * 已更新
     *
     * @property orders 更新後的訂單，依傳入的順序；不含照片，也不含已不存在的訂單
     */
    public data class Updated(val orders: List<RawOrder>) : OrderUpdateResult

    /**
     * 有訂單在畫面不知情時被合併，全部沒有寫入
     *
     * @property current 要更新的訂單目前保存的內容，依傳入的順序；不含已不存在的訂單
     */
    public data class Conflict(val current: List<RawOrder>) : OrderUpdateResult

    /**
     * 失敗；沒有寫入任何資料
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : OrderUpdateResult
}

/** 合併訂單的結果；不是 [Created] 時沒有寫入任何資料，照片的暫存檔也還在原處 */
public sealed interface OrderMergeResult {

    /** 已新增合併後的訂單，來源訂單已標記為已合併 */
    public data object Created : OrderMergeResult

    /**
     * 合併後訂單的編號已被使用
     *
     * @property orderId 已被使用的編號
     */
    public data class IdentifierCollision(val orderId: String) : OrderMergeResult

    /**
     * 計算合併結果之後，有來源訂單改過或刪除
     *
     * @property current 還存在的來源訂單目前保存的內容，依傳入的順序
     */
    public data class SourcesChanged(val current: List<RawOrder>) : OrderMergeResult

    /**
     * 失敗
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : OrderMergeResult
}

/** 讀取全部訂單的結果 */
public sealed interface OrdersReadResult {

    /**
     * 讀取成功
     *
     * @property orders 全部訂單，不含照片
     */
    public data class Loaded(val orders: List<RawOrder>) : OrdersReadResult

    /**
     * 讀取失敗
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : OrdersReadResult
}

/** 讀取訂單照片的結果 */
public sealed interface OrderPhotosReadResult {

    /**
     * 讀取成功
     *
     * @property photos 照片檔，依顯示的順序
     */
    public data class Loaded(val photos: List<PhotoFile>) : OrderPhotosReadResult

    /**
     * 讀取失敗
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : OrderPhotosReadResult
}

/**
 * 串接下一個可能失敗的操作
 *
 * @param T 原本內容的型別
 * @param R 下一個操作的內容型別
 * @param transform 成功時以內容執行的操作
 * @return 成功時是 [transform] 的結果，失敗時是原本的失敗原因
 */
internal inline fun <T, R> PersistenceResult<T>.flatMapSuccess(
    transform: (T) -> PersistenceResult<R>,
): PersistenceResult<R> = when (this) {
    is PersistenceResult.Success -> transform(value)
    is PersistenceResult.Failure -> PersistenceResult.Failure(failure)
}

/**
 * 成功時轉換內容，轉換丟出的例外轉成失敗
 *
 * @param T 原本內容的型別
 * @param R 轉換後內容的型別
 * @param makeFailure 不是 [PersistenceFailureException] 的例外對應的失敗原因
 * @param transform 轉換內容的函式
 * @return 轉換後的內容；原本就失敗時是原本的失敗原因
 */
internal inline fun <T, R> PersistenceResult<T>.mapSuccess(
    makeFailure: (Throwable) -> PersistenceFailure,
    transform: (T) -> R,
): PersistenceResult<R> = flatMapSuccess { catchingFailure(makeFailure) { transform(it) } }

/**
 * 轉成 [OrderRepository] 寫入用的訂單
 *
 * @return 訂單內容與暫存檔照片；有讀不懂的值時是 [PersistenceFailure.DataCorruption] 的失敗
 */
private fun StagedOrder.toOrderInput(): PersistenceResult<OrderInput> =
    order.toLedgerOrder().mapSuccess(PersistenceFailure::SaveFailed) { ledgerOrder ->
        OrderInput(ledgerOrder, stagedPhotoPaths.map(PhotoInput::Staged))
    }

/**
 * 轉換要寫入的訂單與它的基底，都讀得懂才執行 [save]
 *
 * @param base 編輯前讀到的訂單
 * @param save 以轉換後的訂單與基底寫入
 * @return [save] 的結果；有讀不懂的值時是 [PersistenceFailure.DataCorruption] 的失敗
 */
private inline fun StagedOrder.withBase(
    base: RawOrder,
    save: (OrderInput, LedgerOrder) -> PersistenceResult<OrderSaveOutcome>,
): PersistenceResult<OrderSaveOutcome> =
    toOrderInput().flatMapSuccess { input -> base.toLedgerOrder().flatMapSuccess { save(input, it) } }

/**
 * 逐筆轉成領域型別
 *
 * @return 訂單，依原本的順序；有任何一筆讀不懂時是第一個失敗
 */
private fun List<RawOrder>.toLedgerOrders(): PersistenceResult<List<LedgerOrder>> = PersistenceResult.Success(
    map { order ->
        when (val converted = order.toLedgerOrder()) {
            is PersistenceResult.Success -> converted.value
            is PersistenceResult.Failure -> return converted
        }
    },
)

/**
 * 轉成 [OrderRepository] 使用的型別
 *
 * @return 訂單編號與狀態
 * @throws PersistenceFailureException 狀態讀不懂時
 */
private fun RawSeenOrder.toSeenOrder(): SeenOrder =
    SeenOrder(orderId, RecordValues(ORDER_ENTITY, orderId).storedValue("status", status))

/**
 * 轉成交給平台的照片讀取結果
 *
 * @return 照片檔，或失敗的原因
 */
internal fun PersistenceResult<List<PhotoFile>>.toOrderPhotosReadResult(): OrderPhotosReadResult = when (this) {
    is PersistenceResult.Success -> OrderPhotosReadResult.Loaded(value)
    is PersistenceResult.Failure -> OrderPhotosReadResult.Failed(failure.toLedgerFailure())
}

/**
 * 轉成交給平台的新增訂單結果
 *
 * @return 已新增、編號已被使用，或失敗的原因
 */
private fun PersistenceResult<OrderCreationOutcome>.toOrderCreationResult(): OrderCreationResult = when (this) {
    is PersistenceResult.Success -> when (val outcome = value) {
        OrderCreationOutcome.Created -> OrderCreationResult.Created
        is OrderCreationOutcome.IdentifierCollision -> OrderCreationResult.IdentifierCollision(outcome.orderId)
    }
    is PersistenceResult.Failure -> OrderCreationResult.Failed(failure.toLedgerFailure())
}

/**
 * 轉成交給平台的整筆更新結果
 *
 * @return 已儲存、訂單已經在別處改過，或失敗的原因
 */
private fun PersistenceResult<OrderSaveOutcome>.toOrderSaveResult(): OrderSaveResult = when (this) {
    is PersistenceResult.Success -> when (val outcome = value) {
        OrderSaveOutcome.Saved -> OrderSaveResult.Saved
        is OrderSaveOutcome.Conflict -> OrderSaveResult.Conflict(outcome.current?.toRawOrder())
    }
    is PersistenceResult.Failure -> OrderSaveResult.Failed(failure.toLedgerFailure())
}

/**
 * 轉成交給平台的單一欄位更新結果
 *
 * @return 更新後的訂單、有訂單已經被合併，或失敗的原因
 */
private fun PersistenceResult<OrderUpdateOutcome>.toOrderUpdateResult(): OrderUpdateResult = when (this) {
    is PersistenceResult.Success -> when (val outcome = value) {
        is OrderUpdateOutcome.Updated -> OrderUpdateResult.Updated(outcome.orders.map { it.toRawOrder() })
        is OrderUpdateOutcome.Conflict -> OrderUpdateResult.Conflict(outcome.current.map { it.toRawOrder() })
    }
    is PersistenceResult.Failure -> OrderUpdateResult.Failed(failure.toLedgerFailure())
}

/**
 * 轉成交給平台的合併結果
 *
 * @return 已新增、編號已被使用、來源訂單已經改過，或失敗的原因
 */
private fun PersistenceResult<OrderMergeOutcome>.toOrderMergeResult(): OrderMergeResult = when (this) {
    is PersistenceResult.Success -> when (val outcome = value) {
        OrderMergeOutcome.Created -> OrderMergeResult.Created
        is OrderMergeOutcome.IdentifierCollision -> OrderMergeResult.IdentifierCollision(outcome.orderId)
        is OrderMergeOutcome.SourcesChanged -> OrderMergeResult.SourcesChanged(outcome.current.map { it.toRawOrder() })
    }
    is PersistenceResult.Failure -> OrderMergeResult.Failed(failure.toLedgerFailure())
}

/** 失敗原因中代表訂單的名稱 */
private const val ORDER_ENTITY = "LedgerOrder"
