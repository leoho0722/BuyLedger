@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.parity.NaturalAsciiCollator
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Clock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest

/** [LookupLedger] 的測試，使用暫存目錄裡的真實資料庫檔案，名稱排序使用 `NaturalAsciiCollator` */
class LookupLedgerTest {

    /** 每個測試各自的暫存目錄，資料庫與照片都在裡面 */
    private val temporary = TemporaryLedger()

    /** 共用資料庫連線的擁有者，使用檔案驅動與系統時鐘 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 被測試的主檔讀寫 */
    private val lookups = makeLookupLedger(makeLookupRepository(handle, NaturalAsciiCollator()))

    /** 用來建立與讀回訂單，確認主檔的寫入有改寫訂單 */
    private val orders = makeOrderLedger(makeOrderRepository(handle), temporary.location)

    /** 沒有任何項目的主檔，用來比對寫入與讀取的結果 */
    private val emptyCatalog = RawLookupCatalog(emptyList(), emptyList(), emptyList(), emptyList(), emptyList())

    /** 關閉資料庫連線並刪除暫存目錄 */
    @AfterTest
    fun deleteFiles() = runBlocking {
        handle.close()
        temporary.delete()
    }

    /** 驗證新增四種主檔的項目後，寫入的結果與讀回的主檔都依名稱排序，數字依大小排列 */
    @Test
    fun addItem_四種主檔_回傳依名稱排序的目錄() = runTest {
        // Given
        handle.create(temporary.location)

        // When
        lookups.addItem(LedgerLookupKind.CATEGORY, "Item 10", isCardless = false, isBankTransfer = false)
        lookups.addItem(LedgerLookupKind.CATEGORY, "Item 2", isCardless = false, isBankTransfer = false)
        lookups.addItem(LedgerLookupKind.PAYMENT_METHOD, "card", isCardless = true, isBankTransfer = false)
        lookups.addItem(LedgerLookupKind.ORDER_SOURCE, "shop", isCardless = false, isBankTransfer = false)
        val result = lookups.addItem(
            LedgerLookupKind.RECONCILIATION_STATUS,
            "done",
            isCardless = false,
            isBankTransfer = false,
        )

        // Then
        val expected = RawLookupCatalog(
            categories = listOf("Item 2", "Item 10"),
            paymentMethods = listOf(RawPaymentMethod("card", isCardless = true, isBankTransfer = false)),
            orderSources = listOf(RawOrderSource("shop", emptyList(), emptyList())),
            reconciliationStatuses = listOf("done"),
            feeItems = emptyList(),
        )
        assertEquals(CatalogWriteResult.Written(expected, emptyList()), result)
        assertEquals(RawCatalogRead(expected, emptyList()), lookups.fetchCatalog())
    }

    /** 驗證對四種主檔各刪除同名的項目後，寫入的結果與讀回的主檔都不再有這個名稱 */
    @Test
    fun removeItem_四種主檔_目錄不再有這些名稱() = runTest {
        // Given
        handle.create(temporary.location)
        LedgerLookupKind.entries.forEach {
            lookups.addItem(it, "name", isCardless = false, isBankTransfer = false)
        }

        // When
        val results = LedgerLookupKind.entries.map { lookups.removeItem(it, "name") }

        // Then
        assertEquals(CatalogWriteResult.Written(emptyCatalog, emptyList()), results.last())
        assertEquals(RawCatalogRead(emptyCatalog, emptyList()), lookups.fetchCatalog())
    }

    /** 驗證類別與對帳狀態改名會寫入，新名稱去掉頭尾空白後與原名相同或是空白時，回報 `Unchanged` 且不寫入 */
    @Test
    fun renameItem_類別與對帳狀態_改名寫入而沒有改變時回報Unchanged() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addItem(LedgerLookupKind.CATEGORY, "old", isCardless = false, isBankTransfer = false)
        lookups.addItem(LedgerLookupKind.RECONCILIATION_STATUS, "old", isCardless = false, isBankTransfer = false)

        // When
        lookups.renameItem(LedgerManagedLookupKind.CATEGORY, "old", "category")
        val renamed = lookups.renameItem(LedgerManagedLookupKind.RECONCILIATION_STATUS, "old", "status")
        val unchanged = listOf(
            lookups.renameItem(LedgerManagedLookupKind.CATEGORY, "category", " category "),
            lookups.renameItem(LedgerManagedLookupKind.CATEGORY, "category", "  "),
        )

        // Then
        val expected = emptyCatalog.copy(categories = listOf("category"), reconciliationStatuses = listOf("status"))
        assertEquals(CatalogWriteResult.Written(expected, emptyList()), renamed)
        assertEquals(List(2) { CatalogWriteResult.Unchanged }, unchanged)
        assertEquals(RawCatalogRead(expected, emptyList()), lookups.fetchCatalog())
    }

    /** 驗證以過期或已刪除的內容為基底更新主檔時不寫入，仍在的項目交出目前的內容，改名回報名稱衝突 */
    @Test
    fun 主檔的更新與改名_基底過期或項目已刪除_回報衝突且不寫入() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addItem(LedgerLookupKind.PAYMENT_METHOD, "card", isCardless = true, isBankTransfer = false)
        lookups.addItem(LedgerLookupKind.ORDER_SOURCE, "shop", isCardless = false, isBankTransfer = false)
        lookups.addFeeItem(rawFeeItem("fee"))
        val before = lookups.fetchCatalog()
        val card = RawPaymentMethod("card", isCardless = true, isBankTransfer = false)
        val shop = RawOrderSource("shop", emptyList(), emptyList())
        val renamedSource = shop.copy(name = "new")
        suspend fun editPaymentMethod(base: RawPaymentMethod) =
            lookups.applyPaymentMethodEdit(base, "new", isCardless = true, isBankTransfer = false)
        suspend fun updateFee(base: RawFeeItem) =
            lookups.updateFeeItem(base, rawFeeItem("new"), LedgerFeeItemCollision.REFUSE)
        suspend fun updateSource(base: RawOrderSource) =
            lookups.updateOrderSource(base, renamedSource, LedgerOrderSourceCollision.REFUSE)

        // When
        val outdated = listOf(
            editPaymentMethod(card.copy(isCardless = false)),
            updateFee(rawFeeItem("fee", "0.09")),
            updateSource(shop.copy(fees = listOf(RawFeeValue("fee", "0.1")))),
        )
        val removed = listOf(
            editPaymentMethod(card.copy(name = "gone")),
            updateFee(rawFeeItem("gone")),
            updateSource(shop.copy(name = "gone")),
            lookups.renameItem(LedgerManagedLookupKind.CATEGORY, "gone", "new"),
        )

        // Then
        val current = listOf(
            CatalogWriteResult.PaymentMethodConflict(card),
            CatalogWriteResult.FeeItemConflict(rawFeeItem("fee")),
            CatalogWriteResult.OrderSourceConflict(shop),
        )
        val deleted = listOf(
            CatalogWriteResult.PaymentMethodConflict(current = null),
            CatalogWriteResult.FeeItemConflict(current = null),
            CatalogWriteResult.OrderSourceConflict(current = null),
            CatalogWriteResult.NameConflict,
        )
        assertEquals(current, outdated)
        assertEquals(deleted, removed)
        assertEquals(before, lookups.fetchCatalog())
    }

    /** 驗證訂單來源與付款方式都不存在時，兩者一起新增，而且訂單來源接受該付款方式 */
    @Test
    fun addAcceptedPaymentMethod_兩者都不存在_一起新增() = runTest {
        // Given
        handle.create(temporary.location)

        // When
        val result = lookups.addAcceptedPaymentMethod("shop", "bank", isCardless = false, isBankTransfer = true)

        // Then
        val accepted = RawAcceptedPaymentMethod("bank", emptyList())
        val expected = emptyCatalog.copy(
            paymentMethods = listOf(RawPaymentMethod("bank", isCardless = false, isBankTransfer = true)),
            orderSources = listOf(RawOrderSource("shop", emptyList(), listOf(accepted))),
        )
        assertEquals(CatalogWriteResult.Written(expected, emptyList()), result)
    }

    /** 驗證訂單數只計入使用該付款方式的訂單，編輯付款方式後改寫的訂單依編號排序，改為非無卡付款時無卡金額歸零 */
    @Test
    fun countOrders與applyPaymentMethodEdit_訂單使用這個付款方式_回傳依編號排序的改寫訂單() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addItem(LedgerLookupKind.PAYMENT_METHOD, "old", isCardless = true, isBankTransfer = false)
        listOf("A2" to "old", "A1" to "old", "A3" to "other").forEach { (id, paymentMethod) ->
            orders.createOrder(StagedOrder(rawOrder(id).copy(paymentMethod = paymentMethod), emptyList()))
        }

        // When
        val count = lookups.countOrders("old")
        val base = RawPaymentMethod("old", isCardless = true, isBankTransfer = false)
        val result = lookups.applyPaymentMethodEdit(base, "new", isCardless = false, isBankTransfer = true)
        val edited = RawPaymentMethod("new", isCardless = false, isBankTransfer = true)
        val unchanged = lookups.applyPaymentMethodEdit(edited, " ", isCardless = false, isBankTransfer = true)

        // Then
        val affected = listOf("A1", "A2").map {
            rawOrder(it).copy(paymentMethod = "new", cardlessDeductionAmount = "0", cardlessSupplementAmount = "0")
        }
        val catalog = emptyCatalog.copy(
            paymentMethods = listOf(RawPaymentMethod("new", isCardless = false, isBankTransfer = true)),
        )
        assertEquals(OrderCountResult.Counted(2), count)
        assertEquals(CatalogWriteResult.Written(catalog, affected), result)
        assertEquals(CatalogWriteResult.Unchanged, unchanged)
    }

    /** 驗證費用項目新增、改名與刪除都回報寫入後的主檔，改名時也回報費用跟著改名的訂單 */
    @Test
    fun 費用項目_新增改名與刪除_回傳目錄與跟著改名的訂單() = runTest {
        // Given
        handle.create(temporary.location)
        orders.createOrder(StagedOrder(rawOrder("A1").copy(feeEntries = listOf(rawFeeEntry("old"))), emptyList()))

        // When
        val added = lookups.addFeeItem(rawFeeItem("old"))
        val renamed = lookups.updateFeeItem(rawFeeItem("old"), rawFeeItem("new"), LedgerFeeItemCollision.REFUSE)
        val removed = lookups.removeFeeItem("new")

        // Then
        val renamedOrder = rawOrder("A1").copy(feeEntries = listOf(rawFeeEntry("new")))
        val addedCatalog = emptyCatalog.copy(feeItems = listOf(rawFeeItem("old")))
        val renamedCatalog = emptyCatalog.copy(feeItems = listOf(rawFeeItem("new")))
        assertEquals(CatalogWriteResult.Written(addedCatalog, emptyList()), added)
        assertEquals(CatalogWriteResult.Written(renamedCatalog, listOf(renamedOrder)), renamed)
        assertEquals(CatalogWriteResult.Written(emptyCatalog, emptyList()), removed)
    }

    /** 驗證費用項目改名撞到既有名稱時，拒絕會回報 `nameAlreadyUsed` 且不寫入，併入時可以保留既有設定或改用編輯後的設定 */
    @Test
    fun updateFeeItem_新名稱已被使用_依撞名的處理方式寫入() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addFeeItem(rawFeeItem("a", "0.01"))
        lookups.addFeeItem(rawFeeItem("b", "0.02"))
        lookups.addFeeItem(rawFeeItem("c", "0.03"))

        // When
        val first = rawFeeItem("a", "0.01")
        val collided = rawFeeItem("b", "0.04")
        val refused = lookups.updateFeeItem(first, collided, LedgerFeeItemCollision.REFUSE)
        val kept = lookups.updateFeeItem(first, collided, LedgerFeeItemCollision.MERGE_KEEPING_EXISTING)
        val edited = lookups.updateFeeItem(
            rawFeeItem("c", "0.03"),
            rawFeeItem("b", "0.05"),
            LedgerFeeItemCollision.MERGE_USING_EDITED,
        )

        // Then
        val keptCatalog = emptyCatalog.copy(feeItems = listOf(rawFeeItem("b", "0.02"), rawFeeItem("c", "0.03")))
        val editedCatalog = emptyCatalog.copy(feeItems = listOf(rawFeeItem("b", "0.05")))
        assertEquals(CatalogWriteResult.Rejected("nameAlreadyUsed", emptyList()), refused)
        assertEquals(CatalogWriteResult.Written(keptCatalog, emptyList()), kept)
        assertEquals(CatalogWriteResult.Written(editedCatalog, emptyList()), edited)
    }

    /** 驗證帶有費用的訂單來源設定寫入後，回報的主檔與寫入的內容相同 */
    @Test
    fun updateOrderSource_帶有費用的設定_讀回的內容相同() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addFeeItem(rawFeeItem("own"))
        lookups.addFeeItem(rawFeeItem("payment"))
        lookups.addItem(LedgerLookupKind.PAYMENT_METHOD, "card", isCardless = true, isBankTransfer = false)
        lookups.addItem(LedgerLookupKind.ORDER_SOURCE, "shop", isCardless = false, isBankTransfer = false)
        val source = RawOrderSource(
            name = "shop",
            fees = listOf(RawFeeValue("own", "0.1")),
            acceptedPaymentMethods =
                listOf(RawAcceptedPaymentMethod("card", listOf(RawFeeValue("payment", "0.2")))),
        )

        // When
        val base = RawOrderSource("shop", emptyList(), emptyList())
        val result = lookups.updateOrderSource(base, source, LedgerOrderSourceCollision.REFUSE)

        // Then
        val expected = RawLookupCatalog(
            categories = emptyList(),
            paymentMethods = listOf(RawPaymentMethod("card", isCardless = true, isBankTransfer = false)),
            orderSources = listOf(source),
            reconciliationStatuses = emptyList(),
            feeItems = listOf(rawFeeItem("own"), rawFeeItem("payment")),
        )
        assertEquals(CatalogWriteResult.Written(expected, emptyList()), result)
    }

    /** 驗證訂單來源改名撞到既有名稱時，拒絕會回報 `nameAlreadyUsed`，併入時訂單的來源也改為新名稱 */
    @Test
    fun updateOrderSource_改名與撞名_依處理方式寫入並改寫訂單() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addItem(LedgerLookupKind.ORDER_SOURCE, "a", isCardless = false, isBankTransfer = false)
        lookups.addItem(LedgerLookupKind.ORDER_SOURCE, "b", isCardless = false, isBankTransfer = false)
        orders.createOrder(StagedOrder(rawOrder("A1").copy(orderSource = "a"), emptyList()))
        val edited = RawOrderSource("b", emptyList(), emptyList())

        // When
        val base = RawOrderSource("a", emptyList(), emptyList())
        val refused = lookups.updateOrderSource(base, edited, LedgerOrderSourceCollision.REFUSE)
        val merged = lookups.updateOrderSource(base, edited, LedgerOrderSourceCollision.MERGE)

        // Then
        val catalog = emptyCatalog.copy(orderSources = listOf(edited))
        assertEquals(CatalogWriteResult.Rejected("nameAlreadyUsed", emptyList()), refused)
        assertEquals(CatalogWriteResult.Written(catalog, emptyList()), merged)
        assertEquals(OrdersReadResult.Loaded(listOf(rawOrder("A1").copy(orderSource = "b"))), orders.fetchOrders())
    }

    /** 驗證費用項目違反規則時回報對應的原因代碼，計算方式被訂單來源鎖住時還帶出來源名稱，而且不寫入任何資料 */
    @Test
    fun 費用項目的寫入_違反規則_回傳原因代碼與名稱且不寫入() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addFeeItem(rawFeeItem("rate"))
        lookups.addItem(LedgerLookupKind.ORDER_SOURCE, "shop", isCardless = false, isBankTransfer = false)
        val source = RawOrderSource("shop", listOf(RawFeeValue("rate", "0.1")), emptyList())
        val added = RawOrderSource("shop", emptyList(), emptyList())
        lookups.updateOrderSource(added, source, LedgerOrderSourceCollision.REFUSE)
        val before = lookups.fetchCatalog()

        // When
        val results = listOf(
            lookups.addFeeItem(rawFeeItem("  ")),
            lookups.addFeeItem(rawFeeItem("rate")),
            lookups.addFeeItem(rawFeeItem("high", "1.5")),
            lookups.addFeeItem(rawFeeItem("negative", "-1", calculation = "fixedAmount")),
            lookups.updateFeeItem(
                rawFeeItem("rate"),
                rawFeeItem("rate", "1", calculation = "fixedAmount"),
                LedgerFeeItemCollision.REFUSE,
            ),
        )

        // Then
        val expected = listOf(
            CatalogWriteResult.Rejected("emptyName", emptyList()),
            CatalogWriteResult.Rejected("nameAlreadyUsed", emptyList()),
            CatalogWriteResult.Rejected("rateOutOfRange", emptyList()),
            CatalogWriteResult.Rejected("negativeFixedAmount", emptyList()),
            CatalogWriteResult.Rejected("calculationLocked", listOf("shop")),
        )
        assertEquals(expected, results)
        assertEquals(before, lookups.fetchCatalog())
    }

    /** 驗證訂單來源違反規則時回報對應的原因代碼，造成違反的費用項目或付款方式名稱一併帶出，而且不寫入任何資料 */
    @Test
    fun 訂單來源的寫入_違反規則_回傳原因代碼與名稱且不寫入() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addFeeItem(rawFeeItem("fee"))
        lookups.addItem(LedgerLookupKind.PAYMENT_METHOD, "card", isCardless = true, isBankTransfer = false)
        lookups.addItem(LedgerLookupKind.ORDER_SOURCE, "a", isCardless = false, isBankTransfer = false)
        lookups.addItem(LedgerLookupKind.ORDER_SOURCE, "b", isCardless = false, isBankTransfer = false)
        val before = lookups.fetchCatalog()
        val fee = RawFeeValue("fee", "0.1")
        val card = RawAcceptedPaymentMethod("card", emptyList())
        fun source(
            name: String = "a",
            fees: List<RawFeeValue> = emptyList(),
            methods: List<RawAcceptedPaymentMethod> = emptyList(),
        ) = RawOrderSource(name, fees, methods)
        val sources = listOf(
            source(name = "  "),
            source(name = "b"),
            source(fees = listOf(RawFeeValue("missing", "0.1"))),
            source(fees = listOf(fee, fee)),
            source(fees = listOf(RawFeeValue("fee", "2"))),
            source(methods = listOf(RawAcceptedPaymentMethod("missing", emptyList()))),
            source(methods = listOf(card, card)),
            source(fees = listOf(fee), methods = listOf(card.copy(fees = listOf(fee)))),
        )

        // When
        val results = sources.map { lookups.updateOrderSource(source(), it, LedgerOrderSourceCollision.REFUSE) }

        // Then
        val expected = listOf(
            CatalogWriteResult.Rejected("emptyName", emptyList()),
            CatalogWriteResult.Rejected("nameAlreadyUsed", emptyList()),
            CatalogWriteResult.Rejected("unknownFeeItem", listOf("missing")),
            CatalogWriteResult.Rejected("duplicateFeeItem", listOf("fee")),
            CatalogWriteResult.Rejected("invalidValue", listOf("fee")),
            CatalogWriteResult.Rejected("unknownPaymentMethod", listOf("missing")),
            CatalogWriteResult.Rejected("duplicateAcceptedPaymentMethod", listOf("card")),
            CatalogWriteResult.Rejected("feeItemOnSourceAndPaymentMethod", listOf("fee")),
        )
        assertEquals(expected, results)
        assertEquals(before, lookups.fetchCatalog())
    }

    /** 驗證值讀不懂時回報資料損毀，失敗原因指出欄位但不帶名稱，而且不寫入任何資料 */
    @Test
    fun 主檔的寫入_值讀不懂_指出欄位但不帶名稱且不寫入() = runTest {
        // Given
        handle.create(temporary.location)
        val source = RawOrderSource("secret", listOf(RawFeeValue("fee", "x")), emptyList())
        val readableSource = RawOrderSource("secret", emptyList(), emptyList())
        val item = rawFeeItem("secret", "1.2.3")
        val readableItem = rawFeeItem("secret")

        // When
        val results = listOf(
            lookups.addFeeItem(item),
            lookups.updateFeeItem(readableItem, item, LedgerFeeItemCollision.REFUSE),
            lookups.updateFeeItem(item, readableItem, LedgerFeeItemCollision.REFUSE),
            lookups.updateOrderSource(readableSource, source, LedgerOrderSourceCollision.REFUSE),
            lookups.updateOrderSource(source, readableSource, LedgerOrderSourceCollision.REFUSE),
        )

        // Then
        val feeItemFailure =
            LedgerFailure(LedgerFailureKind.DATA_CORRUPTION, "FeeItem", "", "defaultValue", "dataCorruption")
        val orderSourceFailure =
            LedgerFailure(LedgerFailureKind.DATA_CORRUPTION, "OrderSource", "", "fees.value", "dataCorruption")
        val expected = listOf(
            CatalogWriteResult.Failed(feeItemFailure),
            CatalogWriteResult.Failed(feeItemFailure),
            CatalogWriteResult.Failed(feeItemFailure),
            CatalogWriteResult.Failed(orderSourceFailure),
            CatalogWriteResult.Failed(orderSourceFailure),
        )
        assertEquals(expected, results)
        assertEquals(RawCatalogRead(emptyCatalog, emptyList()), lookups.fetchCatalog())
    }

    /** 驗證資料庫關閉後讀取主檔，五種主檔都回報資料庫無法使用，回傳的主檔沒有任何項目 */
    @Test
    fun fetchCatalog_資料庫已關閉_五種都列為失敗() = runTest {
        // Given
        handle.create(temporary.location)
        handle.close()

        // When
        val result = lookups.fetchCatalog()

        // Then
        val failure =
            LedgerFailure(LedgerFailureKind.DATABASE_UNAVAILABLE, "", "", "", "databaseUnavailable")
        val failures = listOf(
            RawCatalogFailure(LookupCatalogKind.ORDER_SOURCE, failure),
            RawCatalogFailure(LookupCatalogKind.CATEGORY, failure),
            RawCatalogFailure(LookupCatalogKind.PAYMENT_METHOD, failure),
            RawCatalogFailure(LookupCatalogKind.RECONCILIATION_STATUS, failure),
            RawCatalogFailure(LookupCatalogKind.FEE_ITEM, failure),
        )
        assertEquals(RawCatalogRead(emptyCatalog, failures), result)
    }

    /** 驗證資料庫關閉後，各種寫入與訂單數的計算都回報資料庫無法使用 */
    @Test
    fun 寫入與計數_資料庫已關閉_都回報資料庫無法使用() = runTest {
        // Given
        handle.create(temporary.location)
        handle.close()
        val source = RawOrderSource("shop", emptyList(), emptyList())

        // When
        val writes = listOf(
            lookups.addItem(LedgerLookupKind.CATEGORY, "name", isCardless = false, isBankTransfer = false),
            lookups.removeItem(LedgerLookupKind.CATEGORY, "name"),
            lookups.renameItem(LedgerManagedLookupKind.CATEGORY, "old", "new"),
            lookups.applyPaymentMethodEdit(
                RawPaymentMethod("old", isCardless = false, isBankTransfer = false),
                "new",
                isCardless = false,
                isBankTransfer = false,
            ),
            lookups.addFeeItem(rawFeeItem("fee")),
            lookups.removeFeeItem("fee"),
            lookups.updateFeeItem(rawFeeItem("fee"), rawFeeItem("fee"), LedgerFeeItemCollision.REFUSE),
            lookups.updateOrderSource(source, source, LedgerOrderSourceCollision.REFUSE),
            lookups.addAcceptedPaymentMethod("shop", "card", isCardless = true, isBankTransfer = false),
        )
        val count = lookups.countOrders("card")

        // Then
        val failure =
            LedgerFailure(LedgerFailureKind.DATABASE_UNAVAILABLE, "", "", "", "databaseUnavailable")
        assertEquals(List(9) { CatalogWriteResult.Failed(failure) }, writes)
        assertEquals(OrderCountResult.Failed(failure), count)
    }

    /**
     * 建立測試用的費用項目
     *
     * @param name 費用項目名稱
     * @param defaultValue 預設值；比例存小數，固定金額存新台幣金額
     * @param calculation 計算方式的保存值，`rate` 或 `fixedAmount`
     * @return 比例基準是收款金額、尾數無條件進位，而且新訂單會自動帶入的 [RawFeeItem]
     */
    private fun rawFeeItem(name: String, defaultValue: String = "0.05", calculation: String = "rate") = RawFeeItem(
        name = name,
        calculation = calculation,
        rateBase = "chargedAmount",
        rounding = "roundUp",
        defaultValue = defaultValue,
        appliesToNewOrders = true,
    )

    /**
     * 建立測試用的訂單費用，以收款金額計算比例 5%，由訂單來源帶入
     *
     * @param name 費用名稱
     * @return 尾數無條件進位的 [RawOrderFeeEntry]
     */
    private fun rawFeeEntry(name: String) =
        RawOrderFeeEntry(name, "rate", "chargedAmount", "roundUp", "0.05", "orderSource")

    /**
     * 建立測試用的訂單，沒有商品、費用、類別、開團、訂單來源與付款方式
     *
     * @param id 訂單編號
     * @return 收款金額 100、無卡折抵 40、無卡補款 25 的 [RawOrder]
     */
    private fun rawOrder(id: String) = RawOrder(
        id = id,
        customerName = "Customer",
        customerInitials = "C",
        customerTier = "new",
        status = "confirmed",
        currency = "TWD",
        dateEpochMillis = 1_700_000_000_000,
        items = emptyList(),
        itemCost = "0",
        domesticShipping = "0",
        internationalShipping = "0",
        foreignDomesticShipping = "0",
        chargedAmount = "100",
        cardlessDeductionAmount = "40",
        cardlessSupplementAmount = "25",
        orderSource = "",
        categories = emptyList(),
        paymentMethod = "",
        notes = "",
        reconciliationStatus = "reconciled",
        campaignNames = emptyList(),
        paymentReceiptStatus = "pending",
        mergedSourceIds = emptyList(),
        feeEntries = emptyList(),
    )
}
