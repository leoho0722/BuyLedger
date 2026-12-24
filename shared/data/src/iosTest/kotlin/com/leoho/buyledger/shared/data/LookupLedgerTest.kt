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

class LookupLedgerTest {

    private val temporary = TemporaryLedger()
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
    private val lookups = makeLookupLedger(handle, NaturalAsciiCollator())
    private val orders = makeOrderLedger(handle, temporary.location)

    private val emptyCatalog = RawLookupCatalog(emptyList(), emptyList(), emptyList(), emptyList(), emptyList())

    @AfterTest
    fun deleteFiles() = runBlocking {
        handle.close()
        temporary.delete()
    }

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

    @Test
    fun countOrders與applyPaymentMethodEdit_訂單使用這個付款方式_回傳依編號排序的改寫訂單() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addItem(LedgerLookupKind.PAYMENT_METHOD, "old", isCardless = true, isBankTransfer = false)
        listOf("A2" to "old", "A1" to "old", "A3" to "other").forEach { (id, paymentMethod) ->
            orders.saveOrder(StagedOrder(rawOrder(id).copy(paymentMethod = paymentMethod), emptyList()))
        }

        // When
        val count = lookups.countOrders("old")
        val result = lookups.applyPaymentMethodEdit("old", "new", isCardless = false, isBankTransfer = true)
        val unchanged = lookups.applyPaymentMethodEdit("new", " ", isCardless = false, isBankTransfer = true)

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

    @Test
    fun 費用項目_新增改名與刪除_回傳目錄與跟著改名的訂單() = runTest {
        // Given
        handle.create(temporary.location)
        orders.saveOrder(StagedOrder(rawOrder("A1").copy(feeEntries = listOf(rawFeeEntry("old"))), emptyList()))

        // When
        val added = lookups.addFeeItem(rawFeeItem("old"))
        val renamed = lookups.updateFeeItem("old", rawFeeItem("new"), LedgerFeeItemCollision.REFUSE)
        val removed = lookups.removeFeeItem("new")

        // Then
        val renamedOrder = rawOrder("A1").copy(feeEntries = listOf(rawFeeEntry("new")))
        val addedCatalog = emptyCatalog.copy(feeItems = listOf(rawFeeItem("old")))
        val renamedCatalog = emptyCatalog.copy(feeItems = listOf(rawFeeItem("new")))
        assertEquals(CatalogWriteResult.Written(addedCatalog, emptyList()), added)
        assertEquals(CatalogWriteResult.Written(renamedCatalog, listOf(renamedOrder)), renamed)
        assertEquals(CatalogWriteResult.Written(emptyCatalog, emptyList()), removed)
    }

    @Test
    fun updateFeeItem_新名稱已被使用_依撞名的處理方式寫入() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addFeeItem(rawFeeItem("a", "0.01"))
        lookups.addFeeItem(rawFeeItem("b", "0.02"))
        lookups.addFeeItem(rawFeeItem("c", "0.03"))

        // When
        val refused = lookups.updateFeeItem("a", rawFeeItem("b", "0.04"), LedgerFeeItemCollision.REFUSE)
        val kept = lookups.updateFeeItem("a", rawFeeItem("b", "0.04"), LedgerFeeItemCollision.MERGE_KEEPING_EXISTING)
        val edited = lookups.updateFeeItem("c", rawFeeItem("b", "0.05"), LedgerFeeItemCollision.MERGE_USING_EDITED)

        // Then
        val keptCatalog = emptyCatalog.copy(feeItems = listOf(rawFeeItem("b", "0.02"), rawFeeItem("c", "0.03")))
        val editedCatalog = emptyCatalog.copy(feeItems = listOf(rawFeeItem("b", "0.05")))
        assertEquals(CatalogWriteResult.Rejected("nameAlreadyUsed", emptyList()), refused)
        assertEquals(CatalogWriteResult.Written(keptCatalog, emptyList()), kept)
        assertEquals(CatalogWriteResult.Written(editedCatalog, emptyList()), edited)
    }

    @Test
    fun updateOrderSource_帶有費用的設定_讀回的內容相同() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addFeeItem(rawFeeItem("own"))
        lookups.addFeeItem(rawFeeItem("payment"))
        lookups.addItem(LedgerLookupKind.PAYMENT_METHOD, "card", isCardless = true, isBankTransfer = false)
        val source = RawOrderSource(
            name = "shop",
            fees = listOf(RawFeeValue("own", "0.1")),
            acceptedPaymentMethods =
                listOf(RawAcceptedPaymentMethod("card", listOf(RawFeeValue("payment", "0.2")))),
        )

        // When
        val result = lookups.updateOrderSource("shop", source, LedgerOrderSourceCollision.REFUSE)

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

    @Test
    fun updateOrderSource_改名與撞名_依處理方式寫入並改寫訂單() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addItem(LedgerLookupKind.ORDER_SOURCE, "a", isCardless = false, isBankTransfer = false)
        lookups.addItem(LedgerLookupKind.ORDER_SOURCE, "b", isCardless = false, isBankTransfer = false)
        orders.saveOrder(StagedOrder(rawOrder("A1").copy(orderSource = "a"), emptyList()))
        val edited = RawOrderSource("b", emptyList(), emptyList())

        // When
        val refused = lookups.updateOrderSource("a", edited, LedgerOrderSourceCollision.REFUSE)
        val merged = lookups.updateOrderSource("a", edited, LedgerOrderSourceCollision.MERGE)

        // Then
        val catalog = emptyCatalog.copy(orderSources = listOf(edited))
        assertEquals(CatalogWriteResult.Rejected("nameAlreadyUsed", emptyList()), refused)
        assertEquals(CatalogWriteResult.Written(catalog, emptyList()), merged)
        assertEquals(OrdersReadResult.Loaded(listOf(rawOrder("A1").copy(orderSource = "b"))), orders.fetchOrders())
    }

    @Test
    fun 費用項目的寫入_違反規則_回傳原因代碼與名稱且不寫入() = runTest {
        // Given
        handle.create(temporary.location)
        lookups.addFeeItem(rawFeeItem("rate"))
        val source = RawOrderSource("shop", listOf(RawFeeValue("rate", "0.1")), emptyList())
        lookups.updateOrderSource("shop", source, LedgerOrderSourceCollision.REFUSE)
        val before = lookups.fetchCatalog()

        // When
        val results = listOf(
            lookups.addFeeItem(rawFeeItem("  ")),
            lookups.addFeeItem(rawFeeItem("rate")),
            lookups.addFeeItem(rawFeeItem("high", "1.5")),
            lookups.addFeeItem(rawFeeItem("negative", "-1", calculation = "fixedAmount")),
            lookups.updateFeeItem(
                "rate",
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
        val results = sources.map { lookups.updateOrderSource("a", it, LedgerOrderSourceCollision.REFUSE) }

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

    @Test
    fun 主檔的寫入_值讀不懂_指出欄位但不帶名稱且不寫入() = runTest {
        // Given
        handle.create(temporary.location)
        val source = RawOrderSource("secret", listOf(RawFeeValue("fee", "x")), emptyList())

        // When
        val results = listOf(
            lookups.addFeeItem(rawFeeItem("secret", "1.2.3")),
            lookups.updateFeeItem("secret", rawFeeItem("secret", "1.2.3"), LedgerFeeItemCollision.REFUSE),
            lookups.updateOrderSource("secret", source, LedgerOrderSourceCollision.REFUSE),
        )

        // Then
        val feeItemFailure =
            LedgerFailure(LedgerFailureKind.DATA_CORRUPTION, "FeeItem", "", "defaultValue", "dataCorruption")
        val orderSourceFailure =
            LedgerFailure(LedgerFailureKind.DATA_CORRUPTION, "OrderSource", "", "fees.value", "dataCorruption")
        val expected = listOf(
            CatalogWriteResult.Failed(feeItemFailure),
            CatalogWriteResult.Failed(feeItemFailure),
            CatalogWriteResult.Failed(orderSourceFailure),
        )
        assertEquals(expected, results)
        assertEquals(RawCatalogRead(emptyCatalog, emptyList()), lookups.fetchCatalog())
    }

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
            lookups.applyPaymentMethodEdit("old", "new", isCardless = false, isBankTransfer = false),
            lookups.addFeeItem(rawFeeItem("fee")),
            lookups.removeFeeItem("fee"),
            lookups.updateFeeItem("fee", rawFeeItem("fee"), LedgerFeeItemCollision.REFUSE),
            lookups.updateOrderSource("shop", source, LedgerOrderSourceCollision.REFUSE),
            lookups.addAcceptedPaymentMethod("shop", "card", isCardless = true, isBankTransfer = false),
        )
        val count = lookups.countOrders("card")

        // Then
        val failure =
            LedgerFailure(LedgerFailureKind.DATABASE_UNAVAILABLE, "", "", "", "databaseUnavailable")
        assertEquals(List(9) { CatalogWriteResult.Failed(failure) }, writes)
        assertEquals(OrderCountResult.Failed(failure), count)
    }

    private fun rawFeeItem(name: String, defaultValue: String = "0.05", calculation: String = "rate") = RawFeeItem(
        name = name,
        calculation = calculation,
        rateBase = "chargedAmount",
        rounding = "roundUp",
        defaultValue = defaultValue,
        appliesToNewOrders = true,
    )

    private fun rawFeeEntry(name: String) =
        RawOrderFeeEntry(name, "rate", "chargedAmount", "roundUp", "0.05", "orderSource")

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
