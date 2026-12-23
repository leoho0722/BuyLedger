package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.FeeItemRejection
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import com.leoho.buyledger.shared.domain.OrderSourceRejection
import com.leoho.buyledger.shared.domain.renamingFeeItem
import com.leoho.buyledger.shared.parity.NaturalAsciiCollator
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.test.runTest

/** 對照檔沒有的行為：讀取失敗、復原，以及名稱只差 Unicode 寫法；其餘由 `RepositoryScenariosParity` 驗證 */
class LookupRepositoryTest {

    private val cardless = PaymentMethodFlags(isCardless = true, isBankTransfer = false)
    private val noFlags = PaymentMethodFlags(isCardless = false, isBankTransfer = false)

    // region 讀取失敗與復原

    @Test
    fun fetchCatalog_一個費用項目讀不懂_其他種類照樣回傳() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog("A"))
        ledger.execute("UPDATE FeeItem SET calculation = 'unknown'")

        // When
        val result = ledger.lookups.fetchCatalog()

        // Then
        val expected = LookupCatalogReadResult(
            catalog = makeCatalog("A").copy(feeItems = emptyList()),
            failures = mapOf(LookupCatalogKind.FEE_ITEM to PersistenceFailure.DataCorruption("FeeItem", "A", "calculation")),
        )
        assertEquals(expected, result)
    }

    @Test
    fun fetchCatalog_資料庫已關閉_每個種類都回報原因() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.handle.close()

        // When
        val result = ledger.lookups.fetchCatalog()

        // Then
        val failures = LookupCatalogKind.entries.associateWith { PersistenceFailure.DatabaseUnavailable }
        assertEquals(LookupCatalogReadResult(LookupCatalog(), failures), result)
    }

    @Test
    fun addItem_寫入後讀不出全部主檔_復原並回傳失敗() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog("A"))
        ledger.execute("UPDATE FeeItem SET calculation = 'unknown'")

        // When
        val failure = ledger.lookups.addItem(LookupKind.CATEGORY, LookupItemAddition("B", noFlags)).failureOrFail()

        // Then
        assertEquals(PersistenceFailure.DataCorruption("FeeItem", "A", "calculation"), failure)
        assertEquals(listOf("A"), ledger.lookups.fetchCatalog().catalog.categories)
    }

    // spectra-scenario: shared-ledger-database / Renaming a category used by a damaged order
    @Test
    fun renameItem_引用的訂單讀不懂_復原並指出訂單() = runTest {
        // Given：前一筆訂單會先改寫，失敗時也要復原
        val ledger = makeMemoryLedger()
        val orders = listOf("A0001", "A0002").map { makeOrder(it).copy(categories = listOf("A")) }
        ledger.insert(makeCatalog("A"), *orders.toTypedArray())
        ledger.execute("UPDATE LedgerOrder SET chargedAmount = 'abc' WHERE id = 'A0002'")

        // When
        val failure = ledger.lookups.renameItem(LookupManagedKind.CATEGORY, LookupItemRename("A", "B")).failureOrFail()

        // Then：把金額改回來，才能讀出全部訂單
        ledger.execute("UPDATE LedgerOrder SET chargedAmount = '100' WHERE id = 'A0002'")
        assertEquals(PersistenceFailure.DataCorruption("LedgerOrder", "A0002", "chargedAmount"), failure)
        assertEquals(makeCatalog("A"), ledger.lookups.fetchCatalog().catalog)
        assertEquals(orders, ledger.fetchOrders())
    }

    @Test
    fun renameItem_讀不懂的訂單沒有引用這個名稱_成功() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val order = makeOrder("A0001").copy(categories = listOf("other"))
        ledger.insert(makeCatalog("A"), order)
        ledger.execute("UPDATE LedgerOrder SET chargedAmount = 'abc'")

        // When
        ledger.lookups.renameItem(LookupManagedKind.CATEGORY, LookupItemRename("A", "B")).valueOrFail()

        // Then
        assertEquals(listOf("B"), ledger.lookups.fetchCatalog().catalog.categories)
    }

    @Test
    fun removeFeeItem_項目的內容讀不懂_仍然刪得掉() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog("A"))
        ledger.execute("UPDATE FeeItem SET calculation = 'unknown'")

        // When
        val catalog = ledger.lookups.removeFeeItem("A").valueOrFail()

        // Then
        assertEquals(emptyList(), catalog.feeItems)
        assertEquals(emptyList(), catalog.orderSourceInfos.single().fees)
    }

    // endregion

    // region 名稱只差 Unicode 寫法

    // spectra-scenario: shared-ledger-database / A name stored in two Unicode forms
    @Test
    fun countOrders與改名_訂單的付款方式是另一種寫法_算得到也會改名() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog(COMPOSED_NAME), makeReferencingOrder(DECOMPOSED_NAME))

        // When
        val count = ledger.lookups.countOrders(COMPOSED_NAME).valueOrFail()
        val result = ledger.lookups.applyPaymentMethodEdit(COMPOSED_NAME, "new", cardless).valueOrFail()

        // Then
        val expectedOrder = makeReferencingOrder(DECOMPOSED_NAME).copy(paymentMethod = "new")
        assertEquals(1, count)
        assertEquals(listOf(expectedOrder), result?.affectedOrders)
        assertEquals(listOf(expectedOrder), ledger.fetchOrders())
        assertEquals(listOf(PaymentMethodInfo("new", cardless)), result?.catalog?.paymentMethods)
        assertEquals("new", result?.catalog?.orderSourceInfos?.single()?.acceptedPaymentMethods?.single()?.paymentMethodName)
    }

    @Test
    fun addItem_已有另一種寫法_不新增第二筆且付款方式更新分類() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog(DECOMPOSED_NAME))

        // When
        LookupKind.entries.forEach {
            ledger.lookups.addItem(it, LookupItemAddition(" $COMPOSED_NAME ", cardless)).valueOrFail()
        }

        // Then
        val expected = makeCatalog(DECOMPOSED_NAME).copy(paymentMethods = listOf(PaymentMethodInfo(DECOMPOSED_NAME, cardless)))
        assertEquals(expected, ledger.lookups.fetchCatalog().catalog)
    }

    @Test
    fun removeItem_保存的是另一種寫法_刪除主檔與訂單來源的引用() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val order = makeReferencingOrder(DECOMPOSED_NAME)
        ledger.insert(makeCatalog(DECOMPOSED_NAME), order)

        // When
        ledger.lookups.removeItem(LookupKind.PAYMENT_METHOD, COMPOSED_NAME).valueOrFail()
        ledger.lookups.removeItem(LookupKind.CATEGORY, COMPOSED_NAME).valueOrFail()
        ledger.lookups.removeItem(LookupKind.RECONCILIATION_STATUS, COMPOSED_NAME).valueOrFail()
        val catalog = ledger.lookups.removeFeeItem(COMPOSED_NAME).valueOrFail()
        val lastCatalog = ledger.lookups.removeItem(LookupKind.ORDER_SOURCE, COMPOSED_NAME).valueOrFail()

        // Then
        val emptySource = OrderSourceInfo(DECOMPOSED_NAME, fees = emptyList(), acceptedPaymentMethods = emptyList())
        assertEquals(LookupCatalog(orderSourceInfos = listOf(emptySource)), catalog)
        assertEquals(LookupCatalog(), lastCatalog)
        assertEquals(listOf(order), ledger.fetchOrders())
    }

    @Test
    fun renameItem_主檔與訂單各是一種寫法_合成一筆並更新訂單() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog(COMPOSED_NAME), makeReferencingOrder(DECOMPOSED_NAME))
        ledger.handle.write { LookupRecords(it).insertCategory(DECOMPOSED_NAME) }.valueOrFail()

        // When
        ledger.lookups.renameItem(LookupManagedKind.CATEGORY, LookupItemRename(COMPOSED_NAME, "new")).valueOrFail()
        val catalog = ledger.lookups
            .renameItem(LookupManagedKind.RECONCILIATION_STATUS, LookupItemRename(DECOMPOSED_NAME, "new"))
            .valueOrFail()
        val unchanged = ledger.lookups
            .renameItem(LookupManagedKind.CATEGORY, LookupItemRename(COMPOSED_NAME, DECOMPOSED_NAME))
            .valueOrFail()

        // Then
        val expected = makeCatalog(COMPOSED_NAME).copy(categories = listOf("new"), reconciliationStatuses = listOf("new"))
        assertEquals(expected, catalog)
        assertEquals(null, unchanged)
        assertEquals(
            listOf(makeReferencingOrder(DECOMPOSED_NAME).copy(categories = listOf("new"), reconciliationStatus = "new")),
            ledger.fetchOrders(),
        )
    }

    @Test
    fun updateFeeItem_名稱是另一種寫法_視為同一個費用項目() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog(DECOMPOSED_NAME), makeReferencingOrder(DECOMPOSED_NAME))
        val edited = makeFeeItem(COMPOSED_NAME).copy(appliesToNewOrders = false)
        val fixedAmount = makeFeeItem("new").copy(calculation = FeeCalculation.FIXED_AMOUNT)

        // When
        val duplicate = ledger.lookups.addFeeItem(edited).valueOrFail()
        val sameName = ledger.update(COMPOSED_NAME, edited)
        val locked = ledger.update(COMPOSED_NAME, fixedAmount)
        val renamed = ledger.update(COMPOSED_NAME, edited.copy(name = "new"))

        // Then
        assertEquals(FeeItemWriteOutcome.Rejected(FeeItemRejection.NameAlreadyUsed), duplicate)
        val stored = edited.copy(name = DECOMPOSED_NAME)
        assertEquals(
            FeeItemWriteOutcome.Written(makeCatalog(DECOMPOSED_NAME).copy(feeItems = listOf(stored)), emptyList()),
            sameName,
        )
        assertEquals(
            FeeItemWriteOutcome.Rejected(FeeItemRejection.CalculationLocked(listOf(DECOMPOSED_NAME))),
            locked,
        )
        val expectedOrder = makeReferencingOrder(DECOMPOSED_NAME).copy(feeEntries = listOf(makeFeeEntry("new")))
        val expectedSource = makeOrderSource(DECOMPOSED_NAME, feeItemName = "new")
        assertEquals(
            FeeItemWriteOutcome.Written(
                makeCatalog(DECOMPOSED_NAME).copy(
                    feeItems = listOf(edited.copy(name = "new")),
                    orderSourceInfos = listOf(expectedSource),
                ),
                listOf(expectedOrder),
            ),
            renamed,
        )
        assertEquals(listOf(expectedOrder), ledger.fetchOrders())
    }

    @Test
    fun updateFeeItem_一筆訂單有兩筆只差寫法的費用_只回傳這筆訂單一次() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val order = makeOrder("A0001").copy(feeEntries = listOf(COMPOSED_NAME, DECOMPOSED_NAME).map(::makeFeeEntry))
        ledger.insert(LookupCatalog(feeItems = listOf(makeFeeItem(COMPOSED_NAME))), order)

        // When
        val outcome = ledger.update(COMPOSED_NAME, makeFeeItem("new"))

        // Then
        val affectedOrders = (outcome as FeeItemWriteOutcome.Written).affectedOrders
        assertEquals(listOf(order.renamingFeeItem(COMPOSED_NAME, "new")), affectedOrders)
        assertEquals(affectedOrders, ledger.fetchOrders())
    }

    @Test
    fun updateFeeItem_新名稱是另一個項目的另一種寫法_併入它並保留它的寫法() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog(DECOMPOSED_NAME).copy(orderSourceInfos = emptyList()))
        ledger.handle.write { LookupRecords(it).insert(makeFeeItem("old")) }.valueOrFail()
        val edited = makeFeeItem(COMPOSED_NAME).copy(appliesToNewOrders = false)

        // When
        val refused = ledger.update("old", edited)
        val merged = ledger.update("old", edited, FeeItemCollisionPolicy.MERGE_USING_EDITED)

        // Then
        assertEquals(FeeItemWriteOutcome.Rejected(FeeItemRejection.NameAlreadyUsed), refused)
        assertEquals(listOf(edited.copy(name = DECOMPOSED_NAME)), (merged as FeeItemWriteOutcome.Written).catalog.feeItems)
    }

    @Test
    fun updateOrderSource_名稱是另一種寫法_視為同一個訂單來源() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog(DECOMPOSED_NAME), makeReferencingOrder(DECOMPOSED_NAME))
        val emptySource = OrderSourceInfo("old", fees = emptyList(), acceptedPaymentMethods = emptyList())
        ledger.handle.write { LookupRecords(it).insert(emptySource) }.valueOrFail()

        // When
        val refused = ledger.update("old", makeOrderSource(COMPOSED_NAME), OrderSourceCollisionPolicy.REFUSE)
        val merged = ledger.update("old", makeOrderSource(COMPOSED_NAME), OrderSourceCollisionPolicy.MERGE)
        val renamed = ledger.update(COMPOSED_NAME, emptySource.copy(name = "new"), OrderSourceCollisionPolicy.REFUSE)

        // Then
        assertEquals(OrderSourceWriteOutcome.Rejected(OrderSourceRejection.NameAlreadyUsed), refused)
        assertEquals(OrderSourceWriteOutcome.Written(makeCatalog(DECOMPOSED_NAME)), merged)
        assertEquals(
            OrderSourceWriteOutcome.Written(
                makeCatalog(DECOMPOSED_NAME).copy(orderSourceInfos = listOf(emptySource.copy(name = "new"))),
            ),
            renamed,
        )
        assertEquals(listOf(makeReferencingOrder(DECOMPOSED_NAME).copy(orderSource = "new")), ledger.fetchOrders())
    }

    @Test
    fun 編輯同一個項目_送出的名稱是另一種寫法_項目與訂單都保留已存的寫法() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val order = makeReferencingOrder(DECOMPOSED_NAME)
        ledger.insert(makeCatalog(DECOMPOSED_NAME), order)

        // When
        val outcome = ledger.update(COMPOSED_NAME, makeOrderSource(COMPOSED_NAME), OrderSourceCollisionPolicy.REFUSE)
        val edit = ledger.lookups.applyPaymentMethodEdit(COMPOSED_NAME, COMPOSED_NAME, cardless).valueOrFail()

        // Then：訂單來源的設定是使用者送出的內容，只有它自己的名稱沿用已存的寫法
        val catalog = makeCatalog(DECOMPOSED_NAME)
            .copy(orderSourceInfos = listOf(makeOrderSource(COMPOSED_NAME).copy(name = DECOMPOSED_NAME)))
        val editedCatalog = catalog.copy(paymentMethods = listOf(PaymentMethodInfo(DECOMPOSED_NAME, cardless)))
        assertEquals(OrderSourceWriteOutcome.Written(catalog), outcome)
        assertEquals(PaymentMethodEditResult(editedCatalog, listOf(order)), edit)
        assertEquals(listOf(order), ledger.fetchOrders())
    }

    // spectra-scenario: shared-ledger-database / Merging into a name stored in another Unicode form
    @Test
    fun 改名後併入_送出的名稱是另一種寫法_引用改用已存的寫法() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val stored = makeCatalog(DECOMPOSED_NAME)
        ledger.insert(stored, makeReferencingOrder("old"))
        ledger.handle.write { database ->
            val records = LookupRecords(database)
            records.insertCategory("old")
            records.insertReconciliationStatus("old")
            records.insert(PaymentMethodInfo("old", noFlags))
            records.insert(makeFeeItem("old"))
            records.insert(makeOrderSource("old"))
        }.valueOrFail()

        // When
        LookupManagedKind.entries.forEach {
            ledger.lookups.renameItem(it, LookupItemRename("old", COMPOSED_NAME)).valueOrFail()
        }
        ledger.lookups.applyPaymentMethodEdit("old", COMPOSED_NAME, cardless).valueOrFail()
        ledger.update("old", makeFeeItem(COMPOSED_NAME), FeeItemCollisionPolicy.MERGE_USING_EDITED)
        val sources = ledger.lookups.fetchCatalog().catalog.orderSourceInfos
        ledger.update("old", makeOrderSource(COMPOSED_NAME), OrderSourceCollisionPolicy.MERGE)

        // Then
        val storedSource = makeOrderSource(DECOMPOSED_NAME)
        assertEquals(setOf(storedSource, storedSource.copy(name = "old")), sources.toSet())
        assertEquals(
            stored.copy(paymentMethods = listOf(PaymentMethodInfo(DECOMPOSED_NAME, cardless))),
            ledger.lookups.fetchCatalog().catalog,
        )
        assertEquals(listOf(makeReferencingOrder(DECOMPOSED_NAME)), ledger.fetchOrders())
    }

    @Test
    fun addAcceptedPaymentMethod_付款方式已有另一種寫法_訂單來源使用已存的寫法() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(LookupCatalog(paymentMethods = listOf(PaymentMethodInfo(DECOMPOSED_NAME, noFlags))))

        // When
        val catalog = ledger.lookups
            .addAcceptedPaymentMethod("A", LookupItemAddition(COMPOSED_NAME, cardless))
            .valueOrFail()

        // Then
        val accepted = AcceptedPaymentMethod(DECOMPOSED_NAME, fees = emptyList())
        assertEquals(listOf(OrderSourceInfo("A", fees = emptyList(), listOf(accepted))), catalog.orderSourceInfos)
    }

    @Test
    fun addAcceptedPaymentMethod_兩個名稱都已有另一種寫法_不變更資料() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog(DECOMPOSED_NAME))

        // When
        val catalog = ledger.lookups
            .addAcceptedPaymentMethod(COMPOSED_NAME, LookupItemAddition(COMPOSED_NAME, cardless))
            .valueOrFail()

        // Then
        assertEquals(makeCatalog(DECOMPOSED_NAME), catalog)
    }

    // endregion

    private val MemoryLedger.lookups: LookupRepository
        get() = LookupRepository(handle, NaturalAsciiCollator())

    private suspend fun MemoryLedger.insert(catalog: LookupCatalog, vararg orders: LedgerOrder) {
        handle.write { database ->
            val records = LookupRecords(database)
            catalog.orderSourceInfos.forEach(records::insert)
            catalog.categories.forEach(records::insertCategory)
            catalog.paymentMethods.forEach(records::insert)
            catalog.reconciliationStatuses.forEach(records::insertReconciliationStatus)
            catalog.feeItems.forEach(records::insert)
            orders.forEach(OrderRecords(database)::insert)
        }.valueOrFail()
    }

    private suspend fun MemoryLedger.fetchOrders() = OrderRepository(handle).fetchOrders().valueOrFail()

    private suspend fun MemoryLedger.update(
        originalName: String,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy = FeeItemCollisionPolicy.REFUSE,
    ) = lookups.updateFeeItem(originalName, edited, onCollision).valueOrFail()

    private suspend fun MemoryLedger.update(
        originalName: String,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ) = lookups.updateOrderSource(originalName, edited, onCollision).valueOrFail()

    /** 五種主檔各有一筆名為 [name] 的項目，訂單來源引用同名的費用項目與付款方式 */
    private fun makeCatalog(name: String) = LookupCatalog(
        orderSourceInfos = listOf(makeOrderSource(name)),
        categories = listOf(name),
        paymentMethods = listOf(PaymentMethodInfo(name, noFlags)),
        reconciliationStatuses = listOf(name),
        feeItems = listOf(makeFeeItem(name)),
    )

    private fun makeOrderSource(name: String, feeItemName: String = name) = OrderSourceInfo(
        name = name,
        fees = listOf(FeeItemValue(feeItemName, "0.01".toBigDecimal())),
        acceptedPaymentMethods = listOf(AcceptedPaymentMethod(name, fees = emptyList())),
    )

    /** 每一種主檔都引用 [name] 的訂單 */
    private fun makeReferencingOrder(name: String) = makeOrder("A0001").copy(
        orderSource = name,
        categories = listOf(name),
        paymentMethod = name,
        reconciliationStatus = name,
        feeEntries = listOf(makeFeeEntry(name)),
    )

    private fun makeFeeEntry(name: String) =
        OrderFeeEntry(makeFeeItem(name), value = "0.01".toBigDecimal(), origin = FeeEntryOrigin.ORDER_SOURCE)

    private companion object {

        /** 「が」的兩種寫法：一個字元，以及「か」加濁點 */
        const val COMPOSED_NAME = "\u304C"
        const val DECOMPOSED_NAME = "\u304B\u3099"
    }
}
