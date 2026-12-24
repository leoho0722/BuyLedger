package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.photo.PhotoFile
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.data.records.OrderRecords

/**
 * 訂單的讀寫；每個函式對應 iOS `OrderService` 的同名操作，寫入各是一個交易
 *
 * @property handle 共用資料庫連線的擁有者
 */
public class OrderRepository(private val handle: DatabaseHandle) {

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
     * 新增一筆訂單
     *
     * @param input 要寫入的訂單與照片
     * @return 新增的結果；編號已存在時不寫入，是 [OrderCreationOutcome.IdentifierCollision]
     */
    public suspend fun createOrder(input: OrderInput): PersistenceResult<OrderCreationOutcome> =
        insertNew(input) {}

    /**
     * 新增或更新一筆訂單，規則和 [saveOrders] 相同
     *
     * @param input 要寫入的訂單與照片
     * @return 寫入的結果
     */
    public suspend fun saveOrder(input: OrderInput): PersistenceResult<Unit> = saveOrders(listOf(input))

    /**
     * 在一個交易內新增或更新多筆訂單
     *
     * 已存在的訂單保留原本的照片，傳入的照片只用在新增；沒有用到的暫存檔在寫入成功後刪除
     *
     * @param inputs 要寫入的訂單與照片
     * @return 寫入的結果
     */
    public suspend fun saveOrders(inputs: List<OrderInput>): PersistenceResult<Unit> =
        handle.writePhotos { database, photoFiles ->
            val records = OrderRecords(database)
            val newPhotos = inputs.filterNot { records.exists(it.order.id) }.associate { it.order.id to it.photos }
            val unusedPhotos = inputs.flatMap { it.photos } - newPhotos.values.flatten().toSet()
            photoFiles.write(newPhotos, unusedPhotos) { photos ->
                inputs.map { it.order }.forEach { order ->
                    if (records.exists(order.id)) {
                        records.update(order)
                    } else {
                        records.insert(order.copy(photos = photos.getValue(order.id)))
                    }
                }
            }
        }

    /**
     * 新增或更新一筆訂單，並以傳入的照片取代原本的照片
     *
     * @param input 要寫入的訂單與照片
     * @return 寫入的結果
     */
    public suspend fun saveOrderPersistingPhotos(input: OrderInput): PersistenceResult<Unit> =
        handle.writePhotos { database, photoFiles ->
            val records = OrderRecords(database)
            val order = input.order
            photoFiles.write(mapOf(order.id to input.photos)) { photos ->
                records.delete(order.id)
                records.insert(order.copy(photos = photos.getValue(order.id)))
            }
        }

    /**
     * 刪除訂單，沒有其他訂單引用的照片檔一併刪除
     *
     * @param orderId 訂單編號
     * @return 刪除的結果；沒有這個編號時不變更資料，仍是成功
     */
    public suspend fun removeOrder(orderId: String): PersistenceResult<Unit> =
        handle.writePhotos { database, photoFiles ->
            photoFiles.write(mapOf(orderId to emptyList())) { OrderRecords(database).delete(orderId) }
        }

    /**
     * 新增合併後的訂單，並把來源訂單標記為已合併
     *
     * @param newOrder 合併後的訂單與照片
     * @param consumedIds 來源訂單的編號，不存在的與合併後訂單自己的編號略過
     * @return 新增的結果；新編號已存在時不寫入，也不標記來源訂單
     */
    public suspend fun mergeOrders(
        newOrder: OrderInput,
        consumedIds: List<String>,
    ): PersistenceResult<OrderCreationOutcome> = insertNew(newOrder) { records ->
        consumedIds.filter { it != newOrder.order.id }.forEach { records.updateStatus(it, OrderStatus.MERGED) }
    }

    /**
     * 編號還沒有人使用時新增訂單，並在同一個交易執行 [writeOthers]
     *
     * @param input 要寫入的訂單與照片
     * @param writeOthers 新增訂單之後要一併完成的寫入
     * @return 新增的結果；編號已被使用時是 [OrderCreationOutcome.IdentifierCollision]
     */
    private suspend fun insertNew(
        input: OrderInput,
        writeOthers: (OrderRecords) -> Unit,
    ): PersistenceResult<OrderCreationOutcome> = handle.writePhotos { database, photoFiles ->
        val records = OrderRecords(database)
        val order = input.order
        if (records.exists(order.id)) return@writePhotos OrderCreationOutcome.IdentifierCollision(order.id)

        photoFiles.write(mapOf(order.id to input.photos)) { photos ->
            records.insert(order.copy(photos = photos.getValue(order.id)))
            writeOthers(records)
        }
        OrderCreationOutcome.Created
    }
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
