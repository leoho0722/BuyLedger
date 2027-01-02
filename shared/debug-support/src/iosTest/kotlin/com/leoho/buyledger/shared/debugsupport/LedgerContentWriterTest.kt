@file:OptIn(ExperimentalForeignApi::class, ExperimentalUuidApi::class)

package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.CampaignRepository
import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.LookupRepository
import com.leoho.buyledger.shared.data.NativeDriverFactory
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.RawCampaign
import com.leoho.buyledger.shared.data.RawFeeItem
import com.leoho.buyledger.shared.data.RawFeeValue
import com.leoho.buyledger.shared.data.RawOrder
import com.leoho.buyledger.shared.data.RawOrderSource
import com.leoho.buyledger.shared.data.RawPaymentMethod
import com.leoho.buyledger.shared.data.RawReminderLink
import com.leoho.buyledger.shared.data.makeLedgerWriter
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlinx.io.files.SystemTemporaryDirectory
import platform.Foundation.NSFileManager
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.time.Clock
import kotlin.uuid.ExperimentalUuidApi
import kotlin.uuid.Uuid

/** 逐筆放進與移除共用資料庫內容的測試 */
class LedgerContentWriterTest {

    /** 驗證同一筆訂單放進兩次時留下後一次的內容與照片，刪除之後讀不到 */
    @Test
    fun putOrder_同一筆放進兩次再刪除_先取代再移除() = runTest {
        withContent {
            // When
            val created = writer.putOrder(order("A1", customer = "小明"), listOf(stagePhoto("first", 1)))
            val replaced = writer.putOrder(order("A1", customer = "小華"), listOf(stagePhoto("second", 2)))
            val saved = orders.fetchOrders().valueOrFail().single()
            val photos = orders.fetchOrderPhotos("A1").valueOrFail()
            val removed = writer.removeOrder("A1")

            // Then
            assertAllWritten(created, replaced, removed)
            assertEquals("小華", saved.customer.name)
            assertEquals(listOf(2L), photos.map { it.photo.byteCount })
            assertEquals(emptyList(), orders.fetchOrders().valueOrFail())
        }
    }

    /** 驗證依顯示的順序讀回照片檔，沒有這筆訂單時是空清單，照片檔不見時回報失敗 */
    @Test
    fun readPhotoPaths_有照片與照片檔不見_依序讀回或回報失敗() = runTest {
        withContent {
            // Given
            writer.putOrder(order("A1", customer = "小明"), listOf(stagePhoto("b", 2), stagePhoto("a", 1)))

            // When
            val loaded = assertIs<PhotoPathsReadResult.Loaded>(photoReader.readPhotoPaths("A1"))
            val byteCounts = loaded.paths.map { SystemFileSystem.metadataOrNull(Path(it))?.size }
            val missingOrder = photoReader.readPhotoPaths("A2")
            SystemFileSystem.delete(Path(loaded.paths.first()))
            val missingFile = photoReader.readPhotoPaths("A1")

            // Then
            assertEquals(listOf<Long?>(2L, 1L), byteCounts)
            assertEquals(PhotoPathsReadResult.Loaded(emptyList()), missingOrder)
            assertIs<PhotoPathsReadResult.Failed>(missingFile)
        }
    }

    /** 驗證只改狀態時其他內容不變，沒有這筆訂單或狀態讀不懂時回報失敗 */
    @Test
    fun updateOrderStatus_有訂單與沒有訂單_只改狀態或回報失敗() = runTest {
        withContent {
            // Given
            writer.putOrder(order("A1", customer = "小明"), emptyList())

            // When
            val updated = writer.updateOrderStatus("A1", "delivered")
            val missing = writer.updateOrderStatus("A2", "delivered")
            val unknown = writer.updateOrderStatus("A1", "lost")

            // Then
            assertEquals(ContentWriteResult.Written, updated)
            assertIs<ContentWriteResult.Failed>(missing)
            assertIs<ContentWriteResult.Failed>(unknown)
            val saved = orders.fetchOrders().valueOrFail().single()
            assertEquals("小明" to OrderStatus.DELIVERED, saved.customer.name to saved.status)
        }
    }

    /** 驗證開團改名時訂單跟著改，名稱重複與開團不存在的提醒連結都不寫入，刪除時一起移除 */
    @Test
    fun putCampaign_改名與重名再刪除_訂單與提醒連結跟著改變() = runTest {
        withContent {
            // Given
            writer.putCampaign(campaign("C1", "春季團"))
            writer.putCampaign(campaign("C2", "夏季團"))
            writer.putOrder(order("A1", customer = "小明").copy(campaignNames = listOf("春季團")), emptyList())
            val link = RawReminderLink("C1", "E1", reminderEpochMillis = 1_000)

            // When
            val linked = writer.putReminderLink(link)
            val unlinked = writer.putReminderLink(link.copy(campaignId = "C9"))
            val renamed = writer.putCampaign(campaign("C1", "秋季團"))
            val repeated = writer.putCampaign(campaign("C2", "秋季團"))
            val namesAfterRename = orders
                .fetchOrders()
                .valueOrFail()
                .single()
                .campaignNames
            val removed = writer.removeCampaign("C1")

            // Then
            assertAllWritten(linked, renamed, removed)
            assertIs<ContentWriteResult.Failed>(unlinked)
            assertIs<ContentWriteResult.Failed>(repeated)
            assertEquals(listOf("秋季團"), namesAfterRename)
            assertEquals(listOf("夏季團"), campaigns.fetchCampaigns().valueOrFail().map { it.name })
            assertEquals(emptyMap(), campaigns.fetchReminderLinks().valueOrFail())
            assertEquals(
                emptyList(),
                orders
                    .fetchOrders()
                    .valueOrFail()
                    .single()
                    .campaignNames,
            )
        }
    }

    /** 驗證像匯入一樣放進開團時允許同名，編號已經存在時回報失敗而且不改變內容 */
    @Test
    fun importCampaigns_同名與編號重複_同名都寫入而重複的不寫入() = runTest {
        withContent {
            // When
            val imported = writer.importCampaigns(listOf(campaign("C1", "春季團"), campaign("C2", "春季團")))
            val repeated = writer.importCampaigns(listOf(campaign("C3", "夏季團"), campaign("C1", "秋季團")))

            // Then
            assertEquals(ContentWriteResult.Written, imported)
            assertIs<ContentWriteResult.Failed>(repeated)
            val saved = campaigns.fetchCampaigns().valueOrFail().map { it.id to it.name }
            assertEquals(setOf("C1" to "春季團", "C2" to "春季團"), saved.toSet())
        }
    }

    /** 驗證每一種主檔放進、修改與移除之後，讀回的內容和傳入的相同 */
    @Test
    fun putLookups_放進修改與移除_讀回傳入的內容() = runTest {
        withContent {
            // Given
            val feeItem = RawFeeItem("手續費", "rate", "chargedAmount", "roundHalfUp", "0.05", appliesToNewOrders = true)
            val source = RawOrderSource("蝦皮", listOf(RawFeeValue("手續費", "0.02")), emptyList())

            // When
            val results = arrayOf(
                writer.putCategory("服飾"),
                writer.putCategory("鞋子"),
                writer.removeCategory("服飾"),
                writer.putReconciliationStatus("已對帳"),
                writer.putPaymentMethod(RawPaymentMethod("轉帳", isCardless = false, isBankTransfer = false)),
                writer.putPaymentMethod(RawPaymentMethod("轉帳", isCardless = false, isBankTransfer = true)),
                writer.putFeeItem(feeItem),
                writer.putFeeItem(feeItem.copy(defaultValue = "0.03")),
                writer.putOrderSource(source),
                writer.putOrderSource(source.copy(name = "IG", fees = emptyList())),
                writer.removeOrderSource("IG"),
                writer.acceptPaymentMethod("蝦皮", RawPaymentMethod("信用卡", false, false)),
            )

            // Then
            assertAllWritten(*results)
            val catalog = lookups.fetchCatalog().catalog
            assertEquals(listOf("鞋子"), catalog.categories)
            assertEquals(listOf("已對帳"), catalog.reconciliationStatuses)
            assertEquals(
                true,
                catalog.paymentMethods
                    .single { it.name == "轉帳" }
                    .flags.isBankTransfer,
            )
            assertEquals(listOf("0.03"), catalog.feeItems.map { CanonicalDecimal.format(it.defaultValue) })
            val saved = catalog.orderSourceInfos.single()
            val savedFees = saved.fees.map { it.feeItemName to CanonicalDecimal.format(it.value) }
            assertEquals(listOf("手續費" to "0.02"), savedFees)
            assertEquals(listOf("信用卡"), saved.acceptedPaymentMethods.map { it.paymentMethodName })
        }
    }

    /** 驗證每一種內容都讀得回寫入時的值 */
    @Test
    fun read_寫入每一種內容_讀回相同的值() = runTest {
        withContent {
            // Given
            val feeItem = RawFeeItem("手續費", "rate", "chargedAmount", "roundHalfUp", "0.05", appliesToNewOrders = true)
            val source = RawOrderSource("蝦皮", listOf(RawFeeValue("手續費", "0.02")), emptyList())
            val payment = RawPaymentMethod("轉帳", isCardless = false, isBankTransfer = true)
            val savedOrder = order("A1", customer = "小明").copy(campaignNames = listOf("春季團"), chargedAmount = "12.5")
            val link = RawReminderLink("C1", "E1", reminderEpochMillis = 1_000)
            assertAllWritten(
                writer.putCategory("服飾"),
                writer.putReconciliationStatus("已對帳"),
                writer.putPaymentMethod(payment),
                writer.putFeeItem(feeItem),
                writer.putOrderSource(source),
                writer.putCampaign(campaign("C1", "春季團")),
                writer.putReminderLink(link),
                writer.putOrder(savedOrder, emptyList()),
            )

            // When
            val read = contentReader.read()

            // Then
            val expected = LedgerContent(
                orders = listOf(savedOrder),
                campaigns = listOf(campaign("C1", "春季團")),
                reminderLinks = listOf(link),
                categories = listOf("服飾"),
                paymentMethods = listOf(payment),
                orderSources = listOf(source),
                reconciliationStatuses = listOf("已對帳"),
                feeItems = listOf(feeItem),
            )
            assertEquals(ContentReadResult.Loaded(expected), read)
        }
    }

    /** 驗證資料庫關閉後讀取是失敗，不是空的內容 */
    @Test
    fun read_資料庫已經關閉_回報失敗() = runTest {
        withContent {
            // Given
            close()

            // When
            val read = contentReader.read()

            // Then
            assertIs<ContentReadResult.Failed>(read)
        }
    }
}

/**
 * 驗證每一次寫入都成功
 *
 * @param results 寫入的結果，依執行的順序
 */
private fun assertAllWritten(vararg results: ContentWriteResult) {
    assertEquals(results.map { ContentWriteResult.Written }, results.toList())
}

/** 每個測試各自的暫存資料庫與它的寫入器 */
private class ContentLedger {

    /** 這次測試專用的暫存目錄，名稱含隨機的 UUID */
    private val root = Path(SystemTemporaryDirectory, "content-${Uuid.random()}").toString()

    /** 測試用的共用資料庫與照片位置，都在 [root] 底下 */
    private val location = LedgerStorageLocation("$root/BuyLedger-shared", "$root/BuyLedger-shared/OrderPhotos")

    /** 測試用的共用資料庫連線 */
    private val handle = DatabaseHandle(NativeDriverFactory(), Clock.System, Dispatchers.Default)

    /** 三個 repository 共用的寫入器 */
    private val ledgerWriter = makeLedgerWriter(handle, Dispatchers.Default)

    /** 讀回訂單的 repository */
    val orders = OrderRepository(handle, ledgerWriter)

    /** 讀回開團的 repository */
    val campaigns = CampaignRepository(handle, ledgerWriter)

    /** 讀回主檔的 repository */
    val lookups = LookupRepository(handle, ledgerWriter, LocalizedStandardNameCollator())

    /** 被測試的 [LedgerContentWriter] */
    val writer = makeContentWriter(handle, orders, campaigns, lookups)

    /** 被測試的 [LedgerPhotoReader] */
    val photoReader = makePhotoReader(orders)

    /** 被測試的 [LedgerContentReader] */
    val contentReader = makeContentReader(orders, campaigns, lookups)

    /** 建立空的資料庫；失敗時測試失敗 */
    @OptIn(LedgerLifecycleApi::class)
    suspend fun create() {
        assertEquals(CreateDatabaseResult.Created, handle.create(location))
    }

    /**
     * 寫出一張照片的暫存檔
     *
     * @param name 檔名
     * @param byteCount 內容的長度
     * @return 暫存檔的路徑
     */
    fun stagePhoto(name: String, byteCount: Int): String {
        val path = Path(location.photoStagingDirectory, name)
        SystemFileSystem.sink(path).buffered().use { it.write(ByteArray(byteCount) { 1 }) }
        return path.toString()
    }

    /** 關閉資料庫 */
    suspend fun close() {
        handle.close()
    }

    /** 關閉資料庫並刪除暫存目錄 */
    suspend fun delete() {
        close()
        NSFileManager.defaultManager.removeItemAtPath(root, error = null)
    }
}

/**
 * 在新的暫存資料庫執行 [block]，結束後刪除
 *
 * @param block 在新的測試資料庫裡執行的區塊
 */
private suspend fun withContent(block: suspend ContentLedger.() -> Unit) {
    val ledger = ContentLedger()
    try {
        ledger.create()
        ledger.block()
    } finally {
        ledger.delete()
    }
}

/**
 * 建立沒有商品與費用的訂單
 *
 * @param id 訂單編號
 * @param customer 客戶名稱
 * @return 狀態是報價中的訂單
 */
private fun order(id: String, customer: String): RawOrder = RawOrder(
    id = id,
    customerName = customer,
    customerInitials = "",
    customerTier = "regular",
    status = "quoting",
    currency = "JPY",
    dateEpochMillis = 1_777_563_000_000,
    items = emptyList(),
    itemCost = "0",
    domesticShipping = "0",
    internationalShipping = "0",
    foreignDomesticShipping = "0",
    chargedAmount = "0",
    cardlessDeductionAmount = "0",
    cardlessSupplementAmount = "0",
    orderSource = "",
    categories = emptyList(),
    paymentMethod = "",
    notes = "",
    reconciliationStatus = "",
    campaignNames = emptyList(),
    paymentReceiptStatus = "pending",
    mergedSourceIds = emptyList(),
    feeEntries = emptyList(),
)

/**
 * 建立沒有結束日期的開團
 *
 * @param id 開團編號
 * @param name 開團名稱
 * @return 進行中的開團
 */
private fun campaign(id: String, name: String): RawCampaign = RawCampaign(
    id = id,
    name = name,
    openDateEpochMillis = 1_777_563_000_000,
    closeDateEpochMillis = null,
    status = "ongoing",
    settledDateEpochMillis = null,
    notes = "",
)

/**
 * 取出 [PersistenceResult] 的成功內容；失敗時測試失敗並顯示原因
 *
 * @param T 內容的型別
 * @return 成功時的內容
 */
private fun <T> PersistenceResult<T>.valueOrFail(): T = assertIs<PersistenceResult.Success<T>>(this, "$this").value
