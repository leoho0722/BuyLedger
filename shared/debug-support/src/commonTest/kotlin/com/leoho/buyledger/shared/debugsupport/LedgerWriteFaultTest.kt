package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.CampaignRemoval
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.FeeItemWriteOutcome
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.LookupRenameOutcome
import com.leoho.buyledger.shared.data.OrderCreationOutcome
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.OrderMergeOutcome
import com.leoho.buyledger.shared.data.OrderSaveOutcome
import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
import com.leoho.buyledger.shared.data.PaymentMethodEditResult
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.ReminderLinkSaveOutcome
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.time.Instant

/** 寫入失敗的替身的測試 */
class LedgerWriteFaultTest {

    /** 寫入內容使用的時間 */
    private val referenceTime = Instant.parse("2026-04-30T15:30:00Z")

    /** 寫入使用的訂單 */
    private val order = makeLedgerSeed(SeedProfile.MINIMAL_ORDERS, referenceTime).orders.first()

    /** 寫入使用的開團 */
    private val campaign = Campaign(
        id = "CAMPAIGN",
        name = "開團",
        openDate = referenceTime,
        closeDate = null,
        status = CampaignStatus.ONGOING,
        settledDate = null,
        notes = "",
    )

    /** 寫入使用的主檔內容 */
    private val lookups = SeedLookups.basic()

    /** 三種操作的每個寫入函式，各自屬於哪個寫入目標；依類別決定目標的函式每一類各列一次 */
    private val writes: List<Write> = makeOrderWrites() + makeCampaignWrites() + makeLookupWrites()

    /** 驗證只指定一個寫入目標時，只有那個目標的寫入失敗而且沒有交給原本的操作，其他寫入照常成功 */
    @Test
    fun makeFaultyEdits_指定一個寫入目標_只有那個目標失敗() = runTest {
        // Given
        assertEquals(LedgerWriteTarget.entries.toSet(), writes.map { it.target }.toSet())

        for (target in LedgerWriteTarget.entries) {
            val recorder = RecordingEdits()
            val edits = wrap(recorder, CountingFault(setOf(target)))

            // When
            val failed = writes.filter { it.perform(edits) is PersistenceResult.Failure }.map { it.name }

            // Then
            assertEquals(writes.filter { it.target == target }.map { it.name }, failed, "$target")
            assertEquals(writes.filter { it.target != target }.map { it.name }, recorder.calls, "$target")
        }
    }

    /** 驗證失敗次數用完之後同一個寫入照常成功，而且每次寫入只詢問一次 */
    @Test
    fun makeFaultyEdits_失敗次數用完_之後照常寫入() = runTest {
        for (write in writes) {
            // Given
            val recorder = RecordingEdits()
            val fault = CountingFault(setOf(write.target), times = 1)
            val edits = wrap(recorder, fault)

            // When
            val first = write.perform(edits)
            val second = write.perform(edits)

            // Then
            assertIs<PersistenceResult.Failure>(first, write.name)
            assertIs<PersistenceResult.Success<*>>(second, write.name)
            assertEquals(listOf(write.name), recorder.calls, write.name)
            assertEquals(2, fault.askedCount, write.name)
        }
    }

    /** 驗證每個寫入目標都指定時，讀取與提醒連結的寫入仍交給原本的操作，也不詢問要不要失敗 */
    @Test
    fun makeFaultyEdits_全部目標失敗_讀取與提醒連結照常() = runTest {
        // Given
        val recorder = RecordingEdits()
        val fault = CountingFault(LedgerWriteTarget.entries.toSet())
        val edits = wrap(recorder, fault)
        val link = CampaignReminderLink(campaign.id, "EVENT", referenceTime)

        // When
        edits.orders.fetchCurrentOrder(order.id)
        edits.campaigns.fetchCurrentCampaigns()
        edits.campaigns.fetchCurrentReminderLink(campaign.id)
        edits.campaigns.saveReminderLink(link)
        edits.campaigns.removeReminderLink(campaign.id)
        edits.lookups.fetchCurrentCatalog()
        edits.lookups.countOrders("信用卡")

        // Then
        val expected = listOf(
            "fetchCurrentOrder",
            "fetchCurrentCampaigns",
            "fetchCurrentReminderLink",
            "saveReminderLink",
            "removeReminderLink",
            "fetchCurrentCatalog",
            "countOrders",
        )
        assertEquals(expected, recorder.calls)
        assertEquals(0, fault.askedCount)
    }

    /** 驗證探查寫入的目標和替身判斷的目標相同：只有注入的那一個回報失敗，沒有注入時都不失敗 */
    @Test
    fun runLedgerWriteProbe_每個寫入目標_只有注入的目標回報失敗() = runTest {
        for (injected in LedgerWriteTarget.entries) {
            // Given
            val edits = wrap(RecordingEdits(), CountingFault(setOf(injected)))

            // When
            val failed = LedgerWriteTarget.entries.filter {
                runLedgerWriteProbe(edits.orders, edits.campaigns, edits.lookups, it)
            }

            // Then
            assertEquals(listOf(injected), failed)
        }
    }

    /**
     * 以同一個失敗設定包住三種操作
     *
     * @param recorder 原本的操作
     * @param fault 決定每次寫入要不要失敗
     * @return 包好的三種操作
     */
    private fun wrap(recorder: RecordingEdits, fault: LedgerWriteFault) = Edits(
        orders = makeFaultyOrderEdits(recorder, fault),
        campaigns = makeFaultyCampaignEdits(recorder, fault),
        lookups = makeFaultyLookupEdits(recorder, fault),
    )

    /**
     * 訂單的每個寫入函式
     *
     * @return 依介面宣告的順序
     */
    private fun makeOrderWrites(): List<Write> {
        val input = OrderInput(order, emptyList())
        val seen = SeenOrder(order.id, order.status)
        return listOf(
            Write(LedgerWriteTarget.ORDER_CREATION, "createOrder") { it.orders.createOrder(input) },
            Write(LedgerWriteTarget.ORDER_SAVE, "saveOrder") { it.orders.saveOrder(input, order) },
            Write(LedgerWriteTarget.ORDER_SAVE, "saveOrderPersistingPhotos") {
                it.orders.saveOrderPersistingPhotos(input, order, emptyList())
            },
            Write(LedgerWriteTarget.ORDER_STATUS_UPDATE, "updateStatus") {
                it.orders.updateStatus(listOf(seen), OrderStatus.PURCHASED)
            },
            Write(LedgerWriteTarget.ORDER_RECEIPT_STATUS_UPDATE, "updateReceiptStatus") {
                it.orders.updateReceiptStatus(seen, PaymentReceiptStatus.RECEIVED)
            },
            Write(LedgerWriteTarget.ORDER_REMOVAL, "removeOrder") { it.orders.removeOrder(order.id) },
            Write(LedgerWriteTarget.ORDER_MERGE, "mergeOrders") { it.orders.mergeOrders(input, listOf(order)) },
        )
    }

    /**
     * 開團的每個寫入函式，不含提醒連結
     *
     * @return 依介面宣告的順序
     */
    private fun makeCampaignWrites(): List<Write> = listOf(
        Write(LedgerWriteTarget.CAMPAIGN, "saveCampaign") { it.campaigns.saveCampaign(campaign, base = null) },
        Write(LedgerWriteTarget.CAMPAIGN, "renameCampaign") { it.campaigns.renameCampaign(campaign, campaign) },
        Write(LedgerWriteTarget.CAMPAIGN, "removeCampaign") { it.campaigns.removeCampaign(campaign.id) },
    )

    /**
     * 主檔的每個寫入函式
     *
     * @return 新增與刪除依主檔的每個種類各列一次，其他依介面宣告的順序
     */
    private fun makeLookupWrites(): List<Write> {
        val addition = LookupItemAddition("名稱", SeedLookups.plainFlags)
        val additions = LookupKind.entries.map { kind ->
            val target = if (kind == LookupKind.CATEGORY) {
                LedgerWriteTarget.CATEGORY_ADDITION
            } else {
                LedgerWriteTarget.OTHER_LOOKUP
            }
            Write(target, "addItem($kind)") { it.lookups.addItem(kind, addition) }
        }
        val removals = LookupKind.entries.map { kind ->
            val target = if (kind == LookupKind.CATEGORY) {
                LedgerWriteTarget.CATEGORY_REMOVAL
            } else {
                LedgerWriteTarget.OTHER_LOOKUP
            }
            Write(target, "removeItem($kind)") { it.lookups.removeItem(kind, "名稱") }
        }
        val paymentMethod = lookups.paymentMethods.first()
        val orderSource = lookups.orderSources.first()
        val feeItem = lookups.feeItems.first()
        val others = listOf(
            Write(LedgerWriteTarget.OTHER_LOOKUP, "renameItem") {
                it.lookups.renameItem(LookupManagedKind.CATEGORY, LookupItemRename("舊", "新"))
            },
            Write(LedgerWriteTarget.OTHER_LOOKUP, "applyPaymentMethodEdit") {
                it.lookups.applyPaymentMethodEdit(paymentMethod, "新", paymentMethod.flags)
            },
            Write(LedgerWriteTarget.OTHER_LOOKUP, "addFeeItem") { it.lookups.addFeeItem(feeItem) },
            Write(LedgerWriteTarget.OTHER_LOOKUP, "removeFeeItem") { it.lookups.removeFeeItem(feeItem.name) },
            Write(LedgerWriteTarget.OTHER_LOOKUP, "updateFeeItem") {
                it.lookups.updateFeeItem(feeItem, feeItem, FeeItemCollisionPolicy.REFUSE)
            },
            Write(LedgerWriteTarget.OTHER_LOOKUP, "updateOrderSource") {
                it.lookups.updateOrderSource(orderSource, orderSource, OrderSourceCollisionPolicy.REFUSE)
            },
            Write(LedgerWriteTarget.OTHER_LOOKUP, "addAcceptedPaymentMethod") {
                it.lookups.addAcceptedPaymentMethod(orderSource.name, addition)
            },
        )
        return additions + removals + others
    }

    /**
     * 一個寫入函式的呼叫
     *
     * @property target 這次寫入屬於的目標
     * @property name 原本的操作收到呼叫時記下的名稱
     * @property perform 以傳入的操作執行一次
     */
    private class Write(
        val target: LedgerWriteTarget,
        val name: String,
        val perform: suspend (Edits) -> PersistenceResult<Any?>,
    )

    /**
     * 包好的三種操作
     *
     * @property orders 訂單操作
     * @property campaigns 開團操作
     * @property lookups 主檔操作
     */
    private class Edits(
        val orders: OrderEdits,
        val campaigns: CampaignEdits,
        val lookups: LookupEdits,
    )

    /**
     * 讓指定的目標失敗有限次數，並記下被詢問幾次
     *
     * @property targets 要失敗的目標
     * @param times 失敗的次數
     */
    private class CountingFault(private val targets: Set<LedgerWriteTarget>, times: Int = Int.MAX_VALUE) :
        LedgerWriteFault {

        /** 剩下的失敗次數 */
        private var remaining = times

        /** 被詢問的次數 */
        var askedCount = 0
            private set

        /**
         * 記下一次詢問，目標相符而且還有次數時要求失敗
         *
         * @param target 要執行的寫入
         * @return 這次寫入是否失敗
         */
        override suspend fun shouldFail(target: LedgerWriteTarget): Boolean {
            askedCount += 1
            if (target !in targets || remaining == 0) return false
            remaining -= 1
            return true
        }
    }

    /** 每個函式都成功、不保存任何資料，只記下被呼叫的函式 */
    private class RecordingEdits :
        OrderEdits,
        CampaignEdits,
        LookupEdits {

        /** 依呼叫順序的函式名稱 */
        val calls = mutableListOf<String>()

        /**
         * 讀取一筆訂單
         *
         * @param orderId 訂單編號
         * @return 一律沒有這筆訂單
         */
        override suspend fun fetchCurrentOrder(orderId: String): PersistenceResult<OrderSnapshot?> =
            record("fetchCurrentOrder", null)

        /**
         * 新增訂單
         *
         * @param input 要新增的訂單與照片
         * @return 一律已新增
         */
        override suspend fun createOrder(input: OrderInput): PersistenceResult<OrderCreationOutcome> =
            record("createOrder", OrderCreationOutcome.Created)

        /**
         * 儲存訂單
         *
         * @param input 要儲存的訂單
         * @param base 編輯前的訂單
         * @return 一律已儲存
         */
        override suspend fun saveOrder(input: OrderInput, base: LedgerOrder): PersistenceResult<OrderSaveOutcome> =
            record("saveOrder", OrderSaveOutcome.Saved)

        /**
         * 儲存訂單與照片
         *
         * @param input 要儲存的訂單與照片
         * @param base 編輯前的訂單
         * @param basePhotoHashes 編輯前的照片雜湊
         * @return 一律已儲存
         */
        override suspend fun saveOrderPersistingPhotos(
            input: OrderInput,
            base: LedgerOrder,
            basePhotoHashes: List<String>,
        ): PersistenceResult<OrderSaveOutcome> = record("saveOrderPersistingPhotos", OrderSaveOutcome.Saved)

        /**
         * 更改訂單狀態
         *
         * @param orders 要更改的訂單
         * @param status 新的狀態
         * @return 一律沒有訂單被改寫
         */
        override suspend fun updateStatus(
            orders: List<SeenOrder>,
            status: OrderStatus,
        ): PersistenceResult<OrderUpdateOutcome> = record("updateStatus", OrderUpdateOutcome.Updated(emptyList()))

        /**
         * 更改收款狀態
         *
         * @param order 要更改的訂單
         * @param receiptStatus 新的收款狀態
         * @return 一律沒有訂單被改寫
         */
        override suspend fun updateReceiptStatus(
            order: SeenOrder,
            receiptStatus: PaymentReceiptStatus,
        ): PersistenceResult<OrderUpdateOutcome> =
            record("updateReceiptStatus", OrderUpdateOutcome.Updated(emptyList()))

        /**
         * 刪除訂單
         *
         * @param orderId 訂單編號
         * @return 一律成功
         */
        override suspend fun removeOrder(orderId: String): PersistenceResult<Unit> = record("removeOrder", Unit)

        /**
         * 合併訂單
         *
         * @param newOrder 合併後的訂單
         * @param sources 來源訂單
         * @return 一律已新增
         */
        override suspend fun mergeOrders(
            newOrder: OrderInput,
            sources: List<LedgerOrder>,
        ): PersistenceResult<OrderMergeOutcome> = record("mergeOrders", OrderMergeOutcome.Created)

        /**
         * 讀取全部開團
         *
         * @return 一律是空清單
         */
        override suspend fun fetchCurrentCampaigns(): PersistenceResult<List<Campaign>> =
            record("fetchCurrentCampaigns", emptyList())

        /**
         * 讀取開團的提醒
         *
         * @param campaignId 開團編號
         * @return 一律沒有提醒
         */
        override suspend fun fetchCurrentReminderLink(campaignId: String): PersistenceResult<CampaignReminderLink?> =
            record("fetchCurrentReminderLink", null)

        /**
         * 儲存開團
         *
         * @param campaign 要儲存的開團
         * @param base 編輯前的開團
         * @return 一律已儲存
         */
        override suspend fun saveCampaign(
            campaign: Campaign,
            base: Campaign?,
        ): PersistenceResult<CampaignSaveOutcome> = record("saveCampaign", CampaignSaveOutcome.Saved)

        /**
         * 改名開團
         *
         * @param campaign 改名後的開團
         * @param base 改名前的開團
         * @return 一律已儲存
         */
        override suspend fun renameCampaign(
            campaign: Campaign,
            base: Campaign,
        ): PersistenceResult<CampaignSaveOutcome> = record("renameCampaign", CampaignSaveOutcome.Saved)

        /**
         * 刪除開團
         *
         * @param campaignId 開團編號
         * @return 一律沒有移除任何開團
         */
        override suspend fun removeCampaign(campaignId: String): PersistenceResult<CampaignRemoval?> =
            record("removeCampaign", null)

        /**
         * 儲存提醒
         *
         * @param link 開團的提醒
         * @return 一律成功
         */
        override suspend fun saveReminderLink(link: CampaignReminderLink): PersistenceResult<ReminderLinkSaveOutcome> =
            record("saveReminderLink", ReminderLinkSaveOutcome.Saved)

        /**
         * 刪除提醒
         *
         * @param campaignId 開團編號
         * @return 一律成功
         */
        override suspend fun removeReminderLink(campaignId: String): PersistenceResult<Unit> =
            record("removeReminderLink", Unit)

        /**
         * 讀取全部主檔
         *
         * @return 一律是沒有任何失敗的空主檔
         */
        override suspend fun fetchCurrentCatalog(): LookupCatalogReadResult {
            calls += "fetchCurrentCatalog"
            return LookupCatalogReadResult(LookupCatalog(), emptyMap())
        }

        /**
         * 計算使用付款方式的訂單數
         *
         * @param paymentMethod 付款方式的名稱
         * @return 一律是 0
         */
        override suspend fun countOrders(paymentMethod: String): PersistenceResult<Int> = record("countOrders", 0)

        /**
         * 新增主檔項目
         *
         * @param kind 主檔的種類
         * @param addition 要新增的內容
         * @return 一律是空主檔
         */
        override suspend fun addItem(
            kind: LookupKind,
            addition: LookupItemAddition,
        ): PersistenceResult<LookupCatalog> = record("addItem($kind)", LookupCatalog())

        /**
         * 刪除主檔項目
         *
         * @param kind 主檔的種類
         * @param name 要刪除的名稱
         * @return 一律是空主檔
         */
        override suspend fun removeItem(kind: LookupKind, name: String): PersistenceResult<LookupCatalog> =
            record("removeItem($kind)", LookupCatalog())

        /**
         * 改名主檔項目
         *
         * @param kind 主檔的種類
         * @param rename 原本的名稱與新名稱
         * @return 一律沒有改變
         */
        override suspend fun renameItem(
            kind: LookupManagedKind,
            rename: LookupItemRename,
        ): PersistenceResult<LookupRenameOutcome?> = record("renameItem", null)

        /**
         * 更新付款方式
         *
         * @param base 原本的付款方式
         * @param newName 新的名稱
         * @param flags 新的分類
         * @return 一律沒有改變
         */
        override suspend fun applyPaymentMethodEdit(
            base: PaymentMethodInfo,
            newName: String,
            flags: PaymentMethodFlags,
        ): PersistenceResult<PaymentMethodEditResult?> = record("applyPaymentMethodEdit", null)

        /**
         * 新增費用項目
         *
         * @param feeItem 要新增的費用項目
         * @return 一律已寫入
         */
        override suspend fun addFeeItem(feeItem: FeeItemInfo): PersistenceResult<FeeItemWriteOutcome> =
            record("addFeeItem", FeeItemWriteOutcome.Written(LookupCatalog(), emptyList()))

        /**
         * 刪除費用項目
         *
         * @param name 費用項目的名稱
         * @return 一律是空主檔
         */
        override suspend fun removeFeeItem(name: String): PersistenceResult<LookupCatalog> =
            record("removeFeeItem", LookupCatalog())

        /**
         * 更新費用項目
         *
         * @param base 原本的費用項目
         * @param edited 更新後的內容
         * @param onCollision 撞名時的處理方式
         * @return 一律已寫入
         */
        override suspend fun updateFeeItem(
            base: FeeItemInfo,
            edited: FeeItemInfo,
            onCollision: FeeItemCollisionPolicy,
        ): PersistenceResult<FeeItemWriteOutcome> =
            record("updateFeeItem", FeeItemWriteOutcome.Written(LookupCatalog(), emptyList()))

        /**
         * 更新訂單來源
         *
         * @param base 原本的訂單來源
         * @param edited 更新後的內容
         * @param onCollision 撞名時的處理方式
         * @return 一律已寫入
         */
        override suspend fun updateOrderSource(
            base: OrderSourceInfo,
            edited: OrderSourceInfo,
            onCollision: OrderSourceCollisionPolicy,
        ): PersistenceResult<OrderSourceWriteOutcome> =
            record("updateOrderSource", OrderSourceWriteOutcome.Written(LookupCatalog()))

        /**
         * 讓訂單來源接受付款方式
         *
         * @param orderSourceName 訂單來源的名稱
         * @param addition 付款方式的內容
         * @return 一律是空主檔
         */
        override suspend fun addAcceptedPaymentMethod(
            orderSourceName: String,
            addition: LookupItemAddition,
        ): PersistenceResult<LookupCatalog> = record("addAcceptedPaymentMethod", LookupCatalog())

        /**
         * 記下呼叫並回報成功
         *
         * @param T 回傳值的型別
         * @param name 函式名稱
         * @param value 回傳值
         * @return 帶 [value] 的成功結果
         */
        private fun <T> record(name: String, value: T): PersistenceResult<T> {
            calls += name
            return PersistenceResult.Success(value)
        }
    }
}
