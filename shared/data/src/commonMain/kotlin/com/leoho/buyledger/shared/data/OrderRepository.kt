package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.photo.PhotoFile
import com.leoho.buyledger.shared.data.photo.PhotoFiles
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.data.records.OrderBaseComparison
import com.leoho.buyledger.shared.data.records.OrderRecords

/**
 * 訂單的讀寫；每個函式對應 iOS `OrderService` 的同名操作，寫入各是一個交易
 *
 * 更新整筆內容要帶編輯前讀到的訂單，已經在別處改過時不寫入，才不會以過期的內容蓋掉它
 *
 * @property handle 共用資料庫連線的擁有者
 * @property writer 帳本寫入的唯一入口
 */
public class OrderRepository @LedgerAssemblyApi constructor(
    private val handle: DatabaseHandle,
    private val writer: LedgerWriter,
) : OrderEdits {

    /**
     * 讀取全部訂單
     *
     * @return 訂單依日期由新到舊，日期相同時依編號；不含照片，照片以 [fetchOrderPhotos] 讀取
     */
    public suspend fun fetchOrders(): PersistenceResult<List<LedgerOrder>> =
        handle.read { OrderRecords(it).fetchAll() }

    /**
     * 讀取一筆訂單的照片檔
     *
     * @param orderId 訂單編號
     * @param excludedHashes 要略過的照片的雜湊，不檢查也不回傳
     * @return 照片依原本的順序，沒有這筆訂單時是空清單；要回傳的照片有任何一張檔案不在或大小不符時失敗
     */
    public suspend fun fetchOrderPhotos(
        orderId: String,
        excludedHashes: Set<String> = emptySet(),
    ): PersistenceResult<List<PhotoFile>> = handle.readPhotos { database, photoFiles ->
        val photos = OrderRecords(database).fetchPhotos(orderId).filterNot { it.sha256 in excludedHashes }
        photoFiles.files(orderId, photos)
    }

    /**
     * 讀取一筆訂單與它的照片清單，排在先前送出的寫入之後，兩者來自同一次讀取
     *
     * @param orderId 訂單編號
     * @return 目前的內容；訂單已經不存在時為 `null`
     */
    override suspend fun fetchCurrentOrder(orderId: String): PersistenceResult<OrderSnapshot?> =
        writer.readAfterWrites {
            handle.read { database ->
                val records = OrderRecords(database)
                records.find(orderId)?.let { OrderSnapshot(it, records.fetchPhotos(orderId)) }
            }
        }

    /**
     * 新增一筆訂單
     *
     * @param input 要寫入的訂單與照片
     * @return 新增的結果；編號已存在時不寫入，是 [OrderCreationOutcome.IdentifierCollision]
     */
    override suspend fun createOrder(input: OrderInput): PersistenceResult<OrderCreationOutcome> = writer.write {
        handle.writePhotos { database, photoFiles ->
            val records = OrderRecords(database)
            if (records.exists(input.order.id)) {
                return@writePhotos LedgerCommit.unchanged(OrderCreationOutcome.IdentifierCollision(input.order.id))
            }

            val operation = records.insertWithPhotos(input, photoFiles, OrderWriteBackOperation::Create)
            LedgerCommit.written(OrderCreationOutcome.Created, operation)
        }
    }

    /**
     * 更新一筆訂單，照片維持原樣；這次交出的照片暫存檔在寫入成功後刪除
     *
     * @param input 要寫入的訂單與照片
     * @param base 編輯前讀到的訂單；和資料庫目前的內容不同時不寫入，照片不比對
     * @return 已儲存，或訂單已經在別處改過
     */
    override suspend fun saveOrder(input: OrderInput, base: LedgerOrder): PersistenceResult<OrderSaveOutcome> =
        saveUnchanged(input, base, basePhotoHashes = null) { records, order, photoFiles ->
            photoFiles.write(photosByOrder = emptyMap(), unusedPhotos = input.photos) {
                records.update(order)
                OrderWriteBackOperation.SaveOrders("saveOrder", listOf(order.toRawOrder()))
            }
        }

    /**
     * 更新一筆訂單，並以傳入的照片取代原本的照片
     *
     * @param input 要寫入的訂單與照片
     * @param base 編輯前讀到的訂單，它的 `photos` 不使用；和資料庫目前的內容不同時不寫入
     * @param basePhotoHashes 編輯前讀到的照片雜湊，依顯示的順序；和資料庫目前的清單或順序不同時不寫入
     * @return 已儲存，或訂單已經在別處改過；沒有寫入時照片的暫存檔也還在原處
     */
    override suspend fun saveOrderPersistingPhotos(
        input: OrderInput,
        base: LedgerOrder,
        basePhotoHashes: List<String>,
    ): PersistenceResult<OrderSaveOutcome> = replaceOrderAndPhotos(input, base, basePhotoHashes)

    /**
     * 更新一筆訂單與它的照片，不比對照片清單，其餘規則和公開的同名函式相同；給不帶照片雜湊的平台入口使用
     *
     * @param input 要寫入的訂單與照片
     * @param base 編輯前讀到的訂單
     * @return 已儲存，或訂單已經在別處改過
     */
    internal suspend fun saveOrderPersistingPhotos(
        input: OrderInput,
        base: LedgerOrder,
    ): PersistenceResult<OrderSaveOutcome> = replaceOrderAndPhotos(input, base, basePhotoHashes = null)

    /**
     * 只更新訂單狀態，其他內容維持資料庫目前的值
     *
     * @param orders 要更新的訂單與呼叫端看到的狀態；已不存在的訂單略過
     * @param status 新的狀態；不可以是 [OrderStatus.MERGED]，只有合併訂單會產生它
     * @return 更新後的訂單；有任何一筆在呼叫端不知情時被合併，就全部不寫入
     */
    override suspend fun updateStatus(
        orders: List<SeenOrder>,
        status: OrderStatus,
    ): PersistenceResult<OrderUpdateOutcome> {
        if (status == OrderStatus.MERGED) {
            val orderId = orders.firstOrNull()?.orderId.orEmpty()
            return PersistenceResult.Failure(PersistenceFailure.UnstorableValue("LedgerOrder", orderId, "status"))
        }
        return updateStored("updateStatus", orders) { it.copy(status = status) }
    }

    /**
     * 只更新一筆訂單的收款狀態，其他內容維持資料庫目前的值
     *
     * @param order 要更新的訂單與呼叫端看到的狀態；已不存在時不寫入
     * @param receiptStatus 新的收款狀態
     * @return 更新後的訂單；它在呼叫端不知情時被合併，就不寫入
     */
    override suspend fun updateReceiptStatus(
        order: SeenOrder,
        receiptStatus: PaymentReceiptStatus,
    ): PersistenceResult<OrderUpdateOutcome> =
        updateStored("updateReceiptStatus", listOf(order)) { it.copy(paymentReceiptStatus = receiptStatus) }

    /**
     * 刪除訂單，沒有其他訂單引用的照片檔一併刪除
     *
     * @param orderId 訂單編號
     * @return 刪除的結果；沒有這個編號時不變更資料，仍是成功
     */
    override suspend fun removeOrder(orderId: String): PersistenceResult<Unit> = writer.write {
        handle.writePhotos { database, photoFiles ->
            val records = OrderRecords(database)
            if (!records.exists(orderId)) return@writePhotos LedgerCommit.unchanged(Unit)

            photoFiles.write(mapOf(orderId to emptyList())) {
                records.delete(orderId)
                LedgerCommit.written(Unit, OrderWriteBackOperation.Remove(orderId))
            }
        }
    }

    /**
     * 新增合併後的訂單，並把來源訂單標記為已合併
     *
     * 來源不比對照片：合併只改來源的狀態，不取代也不刪除它們的照片
     *
     * @param newOrder 合併後的訂單與照片
     * @param sources 計算合併結果時讀到的來源訂單，略過和合併後訂單相同的編號
     * @return 新增的結果；編號已被使用，或任何一筆來源已經改過或刪除時，全部不寫入
     */
    override suspend fun mergeOrders(
        newOrder: OrderInput,
        sources: List<LedgerOrder>,
    ): PersistenceResult<OrderMergeOutcome> = writer.write {
        handle.writePhotos { database, photoFiles ->
            val records = OrderRecords(database)
            val order = newOrder.order
            if (records.exists(order.id)) {
                return@writePhotos LedgerCommit.unchanged(OrderMergeOutcome.IdentifierCollision(order.id))
            }

            val consumedOrders = sources.filter { it.id != order.id }.associateWith { records.find(it.id) }
            val isChanged = consumedOrders.any { (base, stored) ->
                stored == null || !OrderBaseComparison.isUnchanged(stored, base)
            }
            if (isChanged) {
                val current = consumedOrders.values.filterNotNull()
                return@writePhotos LedgerCommit.unchanged(OrderMergeOutcome.SourcesChanged(current))
            }

            val consumedIds = consumedOrders.keys.map { it.id }
            val operation = records.insertWithPhotos(newOrder, photoFiles) { rawOrder, photos ->
                consumedIds.forEach { records.updateStatus(it, OrderStatus.MERGED) }
                OrderWriteBackOperation.Merge(rawOrder, photos, consumedIds)
            }
            LedgerCommit.written(OrderMergeOutcome.Created, operation)
        }
    }

    /**
     * 訂單還是呼叫端讀到的內容時，改寫它並取代它的照片
     *
     * @param input 要寫入的訂單與照片
     * @param base 編輯前讀到的訂單
     * @param basePhotoHashes 編輯前讀到的照片雜湊；`null` 代表不比對照片
     * @return 已儲存，或訂單已經在別處改過
     */
    private suspend fun replaceOrderAndPhotos(
        input: OrderInput,
        base: LedgerOrder,
        basePhotoHashes: List<String>?,
    ): PersistenceResult<OrderSaveOutcome> =
        saveUnchanged(input, base, basePhotoHashes) { records, order, photoFiles ->
            photoFiles.write(mapOf(order.id to input.photos)) { photos ->
                val savedPhotos = photos.getValue(order.id)
                records.delete(order.id)
                records.insert(order.copy(photos = savedPhotos))
                OrderWriteBackOperation.SavePersistingPhotos(order.toRawOrder(), savedPhotos.map(photoFiles::file))
            }
        }

    /**
     * 資料庫的訂單還是 [base] 時才執行 [write]
     *
     * 比對與寫入都在同一次獨占操作內，中間不會插入其他寫入
     *
     * @param input 要寫入的訂單與照片
     * @param base 編輯前讀到的訂單
     * @param basePhotoHashes 編輯前讀到的照片雜湊，連同順序都要和資料庫相同；`null` 代表不比對照片
     * @param write 寫入訂單並回傳寫回操作，收到的訂單已沿用資料庫的日期與商品識別碼
     * @return 已儲存；訂單已經改過時帶目前的內容與照片，已經刪除時沒有內容
     */
    private suspend fun saveUnchanged(
        input: OrderInput,
        base: LedgerOrder,
        basePhotoHashes: List<String>?,
        write: (OrderRecords, LedgerOrder, PhotoFiles) -> OrderWriteBackOperation,
    ): PersistenceResult<OrderSaveOutcome> = writer.write {
        handle.writePhotos { database, photoFiles ->
            val records = OrderRecords(database)
            val stored = records.find(input.order.id)
            val storedPhotos = records.fetchPhotos(input.order.id)
            if (
                stored == null ||
                !OrderBaseComparison.isUnchanged(stored, base) ||
                (basePhotoHashes != null && basePhotoHashes != storedPhotos.map { it.sha256 })
            ) {
                return@writePhotos LedgerCommit.unchanged(OrderSaveOutcome.Conflict(stored, storedPhotos))
            }
            val order = OrderBaseComparison.preservingStoredForm(input.order, stored)
            LedgerCommit.written(OrderSaveOutcome.Saved, write(records, order, photoFiles))
        }
    }

    /**
     * 在一個交易內改寫訂單的一個欄位
     *
     * @param operationName 呼叫端的函式名稱，寫進寫回操作
     * @param seenOrders 要改寫的訂單與呼叫端看到的狀態
     * @param change 由資料庫目前的訂單算出要存回的訂單
     * @return 改寫後的訂單；有任何一筆在呼叫端不知情時被合併，就是還存在的訂單目前的內容
     */
    private suspend fun updateStored(
        operationName: String,
        seenOrders: List<SeenOrder>,
        change: (LedgerOrder) -> LedgerOrder,
    ): PersistenceResult<OrderUpdateOutcome> = writer.write {
        handle.write { database ->
            val records = OrderRecords(database)
            val storedOrders = seenOrders.mapNotNull { seen -> records.find(seen.orderId)?.let { seen to it } }
            val current = storedOrders.map { (_, stored) -> stored }
            if (storedOrders.any { (seen, stored) -> stored.isMerged && seen.status != stored.status }) {
                return@write LedgerCommit.unchanged(OrderUpdateOutcome.Conflict(current))
            }
            if (current.isEmpty()) return@write LedgerCommit.unchanged(OrderUpdateOutcome.Updated(emptyList()))

            val updated = current.map(change).onEach(records::update)
            LedgerCommit.written(
                OrderUpdateOutcome.Updated(updated),
                OrderWriteBackOperation.SaveOrders(operationName, updated.map { it.toRawOrder() }),
            )
        }
    }
}

/** 是否已經併入另一筆訂單 */
private val LedgerOrder.isMerged: Boolean get() = status == OrderStatus.MERGED

/**
 * 新增一筆訂單與它的照片，並在同一個交易執行 [writeOthers]
 *
 * @param T [writeOthers] 回傳值的型別
 * @param input 要寫入的訂單與照片
 * @param photoFiles 照片檔的讀寫
 * @param writeOthers 新增訂單之後要一併完成的寫入，參數是新增的訂單與照片檔
 * @return [writeOthers] 的回傳值
 */
private fun <T> OrderRecords.insertWithPhotos(
    input: OrderInput,
    photoFiles: PhotoFiles,
    writeOthers: (RawOrder, List<PhotoFile>) -> T,
): T = photoFiles.write(mapOf(input.order.id to input.photos)) { photos ->
    val savedPhotos = photos.getValue(input.order.id)
    insert(input.order.copy(photos = savedPhotos))
    writeOthers(input.order.toRawOrder(), savedPhotos.map(photoFiles::file))
}

/**
 * 要寫入的一筆訂單
 *
 * @property order 訂單的內容；寫入時不使用它的 `photos`
 * @property photos 訂單的照片，依顯示的順序
 */
public data class OrderInput(
    val order: LedgerOrder,
    val photos: List<PhotoInput>,
)

/**
 * 呼叫端看到的一筆訂單
 *
 * @property orderId 訂單編號
 * @property status 呼叫端看到的狀態
 */
public data class SeenOrder(val orderId: String, val status: OrderStatus)

/** 新增訂單的結果 */
public sealed interface OrderCreationOutcome {

    /** 已新增 */
    public data object Created : OrderCreationOutcome

    /**
     * 編號已被使用，沒有寫入任何資料，照片的暫存檔也還在原處
     *
     * @property orderId 已被使用的編號
     */
    public data class IdentifierCollision(val orderId: String) : OrderCreationOutcome
}

/** 更新整筆訂單的結果 */
public sealed interface OrderSaveOutcome {

    /** 已儲存 */
    public data object Saved : OrderSaveOutcome

    /**
     * 訂單已經在別處改過，沒有寫入任何資料，照片的暫存檔也還在原處
     *
     * @property current 資料庫目前的訂單，`photos` 是空清單；已經刪除時為 `null`
     * @property currentPhotos 資料庫目前的照片，依顯示的順序，不檢查照片檔；沒有照片或訂單已經刪除時是空清單
     */
    public data class Conflict(val current: LedgerOrder?, val currentPhotos: List<PhotoRef>) : OrderSaveOutcome
}

/** 只更新一個欄位的結果 */
public sealed interface OrderUpdateOutcome {

    /**
     * 已更新
     *
     * @property orders 更新後的訂單，依傳入的順序；不含已不存在的訂單
     */
    public data class Updated(val orders: List<LedgerOrder>) : OrderUpdateOutcome

    /**
     * 有訂單在呼叫端不知情時被合併，全部沒有寫入
     *
     * @property current 要更新的訂單目前的內容，依傳入的順序；不含已不存在的訂單
     */
    public data class Conflict(val current: List<LedgerOrder>) : OrderUpdateOutcome
}

/** 合併訂單的結果；不是 [Created] 時沒有寫入任何資料，照片的暫存檔也還在原處 */
public sealed interface OrderMergeOutcome {

    /** 已新增合併後的訂單，來源訂單已標記為已合併 */
    public data object Created : OrderMergeOutcome

    /**
     * 合併後訂單的編號已被使用
     *
     * @property orderId 已被使用的編號
     */
    public data class IdentifierCollision(val orderId: String) : OrderMergeOutcome

    /**
     * 計算合併結果之後，有來源訂單改過或刪除
     *
     * @property current 還存在的來源訂單目前的內容，依傳入的順序
     */
    public data class SourcesChanged(val current: List<LedgerOrder>) : OrderMergeOutcome
}
