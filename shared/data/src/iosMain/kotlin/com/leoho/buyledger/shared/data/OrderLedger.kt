package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.photo.PhotoFile
import com.leoho.buyledger.shared.data.photo.PhotoInput

/**
 * 交給平台的訂單讀寫，每個函式呼叫 [OrderRepository] 的同名函式
 *
 * 交進來的訂單讀不懂時回傳失敗，不寫入任何資料，照片的暫存檔也還在原處
 */
public class OrderLedger internal constructor(
    handle: DatabaseHandle,
    location: LedgerStorageLocation,
) {

    private val repository = OrderRepository(handle)

    /** 平台放新照片暫存檔的目錄，見 [LedgerStorageLocation.photoStagingDirectory] */
    public val photoStagingDirectory: String = location.photoStagingDirectory

    /** 全部訂單，順序和 [OrderRepository.fetchOrders] 相同；不含照片 */
    public suspend fun fetchOrders(): OrdersReadResult {
        val read = repository.fetchOrders()
            .mapSuccess(PersistenceFailure::FetchFailed) { orders -> orders.map { it.toRawOrder() } }
        return when (read) {
            is PersistenceResult.Success -> OrdersReadResult.Loaded(read.value)
            is PersistenceResult.Failure -> OrdersReadResult.Failed(read.failure.toLedgerFailure())
        }
    }

    /** 訂單的照片檔，依顯示的順序；沒有這筆訂單時是空清單，有任何一張照片檔不在時失敗 */
    public suspend fun fetchOrderPhotos(orderId: String): OrderPhotosReadResult =
        repository.fetchOrderPhotos(orderId).toOrderPhotosReadResult()

    /** 新增一筆訂單；編號已存在時不寫入 */
    public suspend fun createOrder(order: StagedOrder): OrderCreationResult =
        order.toOrderInput().flatMapSuccess { repository.createOrder(it) }.toOrderCreationResult()

    /** 新增或更新一筆訂單；已存在的訂單保留原本的照片 */
    public suspend fun saveOrder(order: StagedOrder): LedgerWriteResult =
        order.toOrderInput().flatMapSuccess { repository.saveOrder(it) }.toLedgerWriteResult()

    /** 在一個交易內新增或更新多筆訂單；有任何一筆讀不懂時全部不寫入 */
    public suspend fun saveOrders(orders: List<StagedOrder>): LedgerWriteResult {
        val inputs = orders.map { order ->
            when (val input = order.toOrderInput()) {
                is PersistenceResult.Success -> input.value
                is PersistenceResult.Failure -> return LedgerWriteResult.Failed(input.failure.toLedgerFailure())
            }
        }
        return repository.saveOrders(inputs).toLedgerWriteResult()
    }

    /** 新增或更新一筆訂單，並以交出的照片取代原本的照片 */
    public suspend fun saveOrderPersistingPhotos(order: StagedOrder): LedgerWriteResult =
        order.toOrderInput().flatMapSuccess { repository.saveOrderPersistingPhotos(it) }.toLedgerWriteResult()

    /** 刪除訂單；沒有這個編號時不變更資料 */
    public suspend fun removeOrder(orderId: String): LedgerWriteResult =
        repository.removeOrder(orderId).toLedgerWriteResult()

    /**
     * 新增合併後的訂單，並把來源訂單標記為已合併；新編號已存在時不寫入
     *
     * @param consumedIds 來源訂單的編號，不存在的略過
     */
    public suspend fun mergeOrders(newOrder: StagedOrder, consumedIds: List<String>): OrderCreationResult =
        newOrder.toOrderInput().flatMapSuccess { repository.mergeOrders(it, consumedIds) }.toOrderCreationResult()
}

/** 建立 [OrderLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別 */
public fun makeOrderLedger(handle: DatabaseHandle, location: LedgerStorageLocation): OrderLedger =
    OrderLedger(handle, location)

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

/** 成功時接著執行 [transform]，失敗時原樣回傳 */
internal inline fun <T, R> PersistenceResult<T>.flatMapSuccess(
    transform: (T) -> PersistenceResult<R>,
): PersistenceResult<R> = when (this) {
    is PersistenceResult.Success -> transform(value)
    is PersistenceResult.Failure -> PersistenceResult.Failure(failure)
}

/** 成功時以 [transform] 轉換內容；轉換丟出的例外轉成 [makeFailure] 的失敗 */
internal inline fun <T, R> PersistenceResult<T>.mapSuccess(
    makeFailure: (Throwable) -> PersistenceFailure,
    transform: (T) -> R,
): PersistenceResult<R> = flatMapSuccess { catchingFailure(makeFailure) { transform(it) } }

private fun StagedOrder.toOrderInput(): PersistenceResult<OrderInput> =
    order.toLedgerOrder().mapSuccess(PersistenceFailure::SaveFailed) { ledgerOrder ->
        OrderInput(ledgerOrder, stagedPhotoPaths.map(PhotoInput::Staged))
    }

internal fun PersistenceResult<List<PhotoFile>>.toOrderPhotosReadResult(): OrderPhotosReadResult = when (this) {
    is PersistenceResult.Success -> OrderPhotosReadResult.Loaded(value)
    is PersistenceResult.Failure -> OrderPhotosReadResult.Failed(failure.toLedgerFailure())
}

private fun PersistenceResult<OrderCreationOutcome>.toOrderCreationResult(): OrderCreationResult = when (this) {
    is PersistenceResult.Success -> when (val outcome = value) {
        OrderCreationOutcome.Created -> OrderCreationResult.Created
        is OrderCreationOutcome.IdentifierCollision -> OrderCreationResult.IdentifierCollision(outcome.orderId)
    }
    is PersistenceResult.Failure -> OrderCreationResult.Failed(failure.toLedgerFailure())
}
