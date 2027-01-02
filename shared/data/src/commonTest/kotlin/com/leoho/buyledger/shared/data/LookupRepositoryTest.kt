package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.nameKey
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
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs

/** 對照檔沒有的行為：讀取失敗、復原、多筆訂單一起重算，以及名稱只差 Unicode 寫法；其餘由 `RepositoryScenariosParity` 驗證 */
class LookupRepositoryTest {

    /** 無卡付款的付款方式分類 */
    private val cardless = PaymentMethodFlags(isCardless = true, isBankTransfer = false)

    /** 兩種分類都不是的付款方式分類 */
    private val noFlags = PaymentMethodFlags(isCardless = false, isBankTransfer = false)

    // region 讀取失敗與復原

    /** 驗證費用項目讀不懂時，只有費用項目是空的，其他種類照樣回傳，並回報該費用項目的名稱與欄位 */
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
            failures = mapOf(
                LookupCatalogKind.FEE_ITEM to PersistenceFailure.DataCorruption("FeeItem", "A", "calculation"),
            ),
        )
        assertEquals(expected, result)
    }

    /** 驗證資料庫已關閉時，主檔都是空的，每個種類都回報 [PersistenceFailure.DatabaseUnavailable] */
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

    /** 驗證寫入後讀不出全部主檔時，交易整個復原，並回傳讀取失敗的原因 */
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
        assertEquals(
            listOf("A"),
            ledger.lookups
                .fetchCatalog()
                .catalog.categories,
        )
    }

    // spectra-scenario: shared-ledger-database / Renaming a category used by a damaged order
    /** 驗證改名時引用舊名稱的訂單讀不懂，交易整個復原，並回報該訂單的編號與欄位 */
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

    // spectra-scenario: lookup-management / A rename writes the stored lookup and the stored orders in one transaction / renames with a failing write
    // spectra-scenario: lookup-management / A failed rename rewrites no orders
    /** 驗證改寫訂單的寫入失敗時，不論新名稱是否已存在，主檔與訂單都不變，也不通知其他畫面重新讀取 */
    @Test
    fun renameItem_改寫訂單失敗_主檔與訂單都不變() = runTest {
        for (categories in listOf(listOf("服飾"), listOf("服飾", "衣著"))) {
            // Given
            val ledger = makeMemoryLedger()
            val catalog = LookupCatalog(categories = categories)
            val orders =
                categories.mapIndexed { index, name -> makeOrder("A000$index").copy(categories = listOf(name)) }
            ledger.insert(catalog, *orders.toTypedArray())
            ledger.execute(
                "CREATE TRIGGER RejectOrderCategory BEFORE INSERT ON OrderCategory " +
                    "BEGIN SELECT RAISE(ABORT, 'rejected'); END",
            )
            val initialSequence = ledger.handle.changes.sequence.value

            // When
            ledger.lookups.renameItem(LookupManagedKind.CATEGORY, LookupItemRename("服飾", "衣著")).failureOrFail()

            // Then
            assertEquals(catalog, ledger.lookups.fetchCatalog().catalog)
            assertEquals(orders, ledger.fetchOrders())
            assertEquals(initialSequence, ledger.handle.changes.sequence.value)
        }
    }

    // spectra-scenario: lookup-management / Recomputation and lookup update are atomic
    /** 驗證修正付款方式的分類時，重新計算的訂單寫入失敗，分類與訂單都不變 */
    @Test
    fun applyPaymentMethodEdit_重新計算的訂單寫入失敗_分類與訂單都不變() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val paymentMethod = PaymentMethodInfo("無卡", cardless)
        val catalog = LookupCatalog(paymentMethods = listOf(paymentMethod))
        val order = makeOrder("A0001").copy(
            paymentMethod = "無卡",
            cardlessDeductionAmount = "50".toBigDecimal(),
        )
        ledger.insert(catalog, order)
        ledger.rejectOrderUpdates()

        // When
        ledger.lookups.applyPaymentMethodEdit(paymentMethod, "無卡", noFlags).failureOrFail()

        // Then
        assertEquals(catalog, ledger.lookups.fetchCatalog().catalog)
        assertEquals(listOf(order), ledger.fetchOrders())
    }

    // spectra-scenario: order-fee-items / A failed rename changes nothing
    /** 驗證費用項目改名時改寫訂單失敗，費用項目、訂單來源與訂單都留在舊名稱 */
    @Test
    fun updateFeeItem_改寫訂單失敗_費用項目訂單來源與訂單都不變() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val order = makeOrder("A0001").copy(feeEntries = listOf(makeFeeEntry("金流手續費")))
        ledger.insert(makeCatalog("金流手續費"), order)
        ledger.rejectOrderUpdates()

        // When
        ledger.lookups
            .updateFeeItem(makeFeeItem("金流手續費"), makeFeeItem("金流費"), FeeItemCollisionPolicy.REFUSE)
            .failureOrFail()

        // Then
        assertEquals(makeCatalog("金流手續費"), ledger.lookups.fetchCatalog().catalog)
        assertEquals(listOf(order), ledger.fetchOrders())
    }

    // spectra-scenario: order-fee-items / Changing a fee item's rate leaves existing orders unchanged
    /** 驗證改訂單來源的費率時，既有訂單的費率與金額都不變 */
    @Test
    fun updateOrderSource_改費率_既有訂單的費用不變() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val order = makeOrder("A0001").copy(orderSource = "蝦皮", feeEntries = listOf(makeFeeEntry("蝦皮")))
        ledger.insert(makeCatalog("蝦皮"), order)
        val edited = makeOrderSource("蝦皮").copy(fees = listOf(FeeItemValue("蝦皮", "0.06".toBigDecimal())))

        // When
        val outcome = ledger.update("蝦皮", edited, OrderSourceCollisionPolicy.REFUSE)

        // Then
        assertIs<OrderSourceWriteOutcome.Written>(outcome)
        assertEquals(
            listOf(edited),
            ledger.lookups
                .fetchCatalog()
                .catalog.orderSourceInfos,
        )
        assertEquals(listOf(order), ledger.fetchOrders())
    }

    // spectra-scenario: order-fee-items / A fixed amount item
    // spectra-scenario: order-fee-items / A rate item with the foreign card payment base
    /** 驗證固定金額與以外幣刷卡金額為基準的比例項目，新增後讀回相同的設定 */
    @Test
    fun addFeeItem_固定金額與外幣刷卡的比例_讀回相同的設定() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val packing = makeFeeItem("包材費").copy(
            calculation = FeeCalculation.FIXED_AMOUNT,
            defaultValue = "30".toBigDecimal(),
        )
        val cardFee = makeFeeItem("刷卡手續費").copy(
            rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT,
            rounding = FeeRounding.UNROUNDED,
            defaultValue = "0.015".toBigDecimal(),
        )

        // When
        listOf(packing, cardFee).forEach { feeItem ->
            assertIs<FeeItemWriteOutcome.Written>(ledger.lookups.addFeeItem(feeItem).valueOrFail())
        }

        // Then
        assertEquals(
            setOf(packing, cardFee),
            ledger.lookups
                .fetchCatalog()
                .catalog.feeItems
                .toSet(),
        )
    }

    /** 驗證讀不懂的訂單沒有引用舊名稱時，改名仍然成功 */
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
        assertEquals(
            listOf("B"),
            ledger.lookups
                .fetchCatalog()
                .catalog.categories,
        )
    }

    /** 驗證費用項目的內容讀不懂時，仍然可以刪除，並從訂單來源移除它 */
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

    // region 多筆訂單一起重算

    // spectra-scenario: lookup-management / Recomputation reads the orders stored when the write runs
    // spectra-scenario: lookup-management / Recomputation reads the orders stored when the write runs / orders not yet loaded into memory
    /** 驗證取消付款方式的無卡分類時，已存的每一筆訂單都清除無卡折抵與補款，不需要先讀出訂單 */
    @Test
    fun applyPaymentMethodEdit_取消無卡分類_已存的每筆訂單都清除無卡金額() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val method = PaymentMethodInfo("無卡", cardless)
        val amounts = mapOf("A0001" to 100, "A0002" to 50)
        val orders = amounts.map { (id, amount) ->
            makeOrder(id).copy(
                paymentMethod = method.name,
                cardlessDeductionAmount = amount.toBigDecimal(),
                cardlessSupplementAmount = amount.toBigDecimal(),
            )
        }
        ledger.insert(makeCatalog("名稱").copy(paymentMethods = listOf(method)), *orders.toTypedArray())

        // When
        val count = ledger.lookups.countOrders(method.name).valueOrFail()
        val outcome = ledger.lookups.applyPaymentMethodEdit(method, method.name, noFlags).valueOrFail()

        // Then
        val result = assertIs<PaymentMethodEditResult.Written>(outcome)
        assertEquals(2, count)
        assertEquals(amounts.keys.map { makeOrder(it).copy(paymentMethod = method.name) }, ledger.fetchOrders())
        assertEquals(listOf(PaymentMethodInfo(method.name, noFlags)), result.catalog.paymentMethods)
    }

    // endregion

    // region 名稱只差 Unicode 寫法

    // spectra-scenario: shared-ledger-database / A name stored in two Unicode forms
    /** 驗證名稱只差 Unicode 寫法時，[LookupRepository.countOrders] 仍算得到訂單，改付款方式也會更新訂單 */
    @Test
    fun countOrders與改名_訂單的付款方式是另一種寫法_算得到也會改名() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog(COMPOSED_NAME), makeReferencingOrder(DECOMPOSED_NAME))

        // When
        val count = ledger.lookups.countOrders(COMPOSED_NAME).valueOrFail()
        val base = PaymentMethodInfo(COMPOSED_NAME, noFlags)
        val outcome = ledger.lookups.applyPaymentMethodEdit(base, "new", cardless).valueOrFail()

        // Then
        val result = assertIs<PaymentMethodEditResult.Written>(outcome)
        val expectedOrder = makeReferencingOrder(DECOMPOSED_NAME).copy(paymentMethod = "new")
        assertEquals(1, count)
        assertEquals(listOf(expectedOrder), result.affectedOrders)
        assertEquals(listOf(expectedOrder), ledger.fetchOrders())
        assertEquals(listOf(PaymentMethodInfo("new", cardless)), result.catalog.paymentMethods)
        assertEquals(
            "new",
            result.catalog.orderSourceInfos
                .single()
                .acceptedPaymentMethods
                .single()
                .paymentMethodName,
        )
    }

    /** 驗證名稱只差 Unicode 寫法時不新增第二筆，付款方式只更新分類，名稱沿用已存的寫法 */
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
        val expected =
            makeCatalog(DECOMPOSED_NAME).copy(paymentMethods = listOf(PaymentMethodInfo(DECOMPOSED_NAME, cardless)))
        assertEquals(expected, ledger.lookups.fetchCatalog().catalog)
    }

    /** 驗證名稱只差 Unicode 寫法時，刪除主檔項目也會從訂單來源移除引用，訂單保留原本的名稱 */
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

    /** 驗證主檔與訂單各用一種寫法時，改名後合成一筆，並更新訂單 */
    @Test
    fun renameItem_主檔與訂單各是一種寫法_合成一筆並更新訂單() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.insert(makeCatalog(COMPOSED_NAME), makeReferencingOrder(DECOMPOSED_NAME))
        ledger.handle.write { LookupRecords(it).insertCategory(DECOMPOSED_NAME) }.valueOrFail()

        // When
        ledger.lookups.renameItem(LookupManagedKind.CATEGORY, LookupItemRename(COMPOSED_NAME, "new")).valueOrFail()
        val renamed = ledger.lookups
            .renameItem(LookupManagedKind.RECONCILIATION_STATUS, LookupItemRename(DECOMPOSED_NAME, "new"))
            .valueOrFail()
        val unchanged = ledger.lookups
            .renameItem(LookupManagedKind.CATEGORY, LookupItemRename(COMPOSED_NAME, DECOMPOSED_NAME))
            .valueOrFail()

        // Then
        val expected =
            makeCatalog(COMPOSED_NAME).copy(categories = listOf("new"), reconciliationStatuses = listOf("new"))
        assertEquals(LookupRenameOutcome.Written(expected), renamed)
        assertEquals(null, unchanged)
        val expectedOrder = makeReferencingOrder(DECOMPOSED_NAME)
            .copy(categories = listOf("new"), reconciliationStatus = "new")
        assertEquals(listOf(expectedOrder), ledger.fetchOrders())
    }

    /** 驗證名稱只差 Unicode 寫法時視為同一個費用項目：新增被拒絕，更新沿用已存的寫法，改名時一併更新訂單來源與訂單 */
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

    /** 驗證一筆訂單有兩筆只差寫法的費用時，改名後只回傳這筆訂單一次，而且內容已更新 */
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

    /**
     * 驗證新名稱撞上另一個只差寫法的費用項目時，[FeeItemCollisionPolicy.REFUSE] 會拒絕；
     * [FeeItemCollisionPolicy.MERGE_USING_EDITED] 會併入，名稱沿用它的寫法，設定採用編輯後的內容
     */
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
        assertEquals(
            listOf(edited.copy(name = DECOMPOSED_NAME)),
            (merged as FeeItemWriteOutcome.Written).catalog.feeItems,
        )
    }

    /** 驗證訂單來源的名稱只差 Unicode 寫法時視為同一個來源：撞名時拒絕，可以併入，改名時一併更新訂單 */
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

    /** 驗證送出的名稱只差寫法時視為編輯同一個項目：訂單來源自己的名稱、付款方式主檔與訂單保留已存的寫法，訂單來源收取的費用與接受的付款方式照送出的寫法 */
    @Test
    fun 編輯同一個項目_送出的名稱是另一種寫法_項目與訂單都保留已存的寫法() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val order = makeReferencingOrder(DECOMPOSED_NAME)
        ledger.insert(makeCatalog(DECOMPOSED_NAME), order)

        // When
        val outcome = ledger.update(COMPOSED_NAME, makeOrderSource(COMPOSED_NAME), OrderSourceCollisionPolicy.REFUSE)
        val base = PaymentMethodInfo(COMPOSED_NAME, noFlags)
        val edit = ledger.lookups.applyPaymentMethodEdit(base, COMPOSED_NAME, cardless).valueOrFail()

        // Then：訂單來源的設定是使用者送出的內容，只有它自己的名稱沿用已存的寫法
        val catalog = makeCatalog(DECOMPOSED_NAME)
            .copy(orderSourceInfos = listOf(makeOrderSource(COMPOSED_NAME).copy(name = DECOMPOSED_NAME)))
        val editedCatalog = catalog.copy(paymentMethods = listOf(PaymentMethodInfo(DECOMPOSED_NAME, cardless)))
        assertEquals(OrderSourceWriteOutcome.Written(catalog), outcome)
        assertEquals(PaymentMethodEditResult.Written(editedCatalog, listOf(order)), edit)
        assertEquals(listOf(order), ledger.fetchOrders())
    }

    // spectra-scenario: shared-ledger-database / Merging into a name stored in another Unicode form
    /** 驗證把 `old` 改名併入只差寫法的名稱時，主檔與訂單的引用都改用已存的寫法 */
    @Test
    fun 改名後併入_送出的名稱是另一種寫法_引用改用已存的寫法() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val stored = makeCatalog(DECOMPOSED_NAME)
        ledger.insert(stored, makeReferencingOrder("old"))
        ledger.handle
            .write { database ->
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
        val oldMethod = PaymentMethodInfo("old", noFlags)
        ledger.lookups.applyPaymentMethodEdit(oldMethod, COMPOSED_NAME, cardless).valueOrFail()
        ledger.update("old", makeFeeItem(COMPOSED_NAME), FeeItemCollisionPolicy.MERGE_USING_EDITED)
        val sources = ledger.lookups
            .fetchCatalog()
            .catalog.orderSourceInfos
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

    /** 驗證付款方式已有只差寫法的名稱時，新增的訂單來源接受已存的寫法 */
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

    /** 驗證訂單來源與付款方式都已有只差寫法的名稱時，不變更任何資料 */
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

    /** [MemoryLedger] 的 [LookupRepository]，排序使用 [NaturalAsciiCollator] */
    private val MemoryLedger.lookups: LookupRepository
        get() = makeLookupRepository(handle, NaturalAsciiCollator())

    /**
     * 把主檔與訂單寫入 [MemoryLedger]，寫入失敗時測試失敗
     *
     * @param catalog 要寫入的主檔
     * @param orders 要寫入的訂單
     */
    private suspend fun MemoryLedger.insert(catalog: LookupCatalog, vararg orders: LedgerOrder) {
        handle
            .write { database ->
                val records = LookupRecords(database)
                catalog.orderSourceInfos.forEach(records::insert)
                catalog.categories.forEach(records::insertCategory)
                catalog.paymentMethods.forEach(records::insert)
                catalog.reconciliationStatuses.forEach(records::insertReconciliationStatus)
                catalog.feeItems.forEach(records::insert)
                orders.forEach(OrderRecords(database)::insert)
            }.valueOrFail()
    }

    /** 讓之後更新訂單的寫入失敗 */
    private fun MemoryLedger.rejectOrderUpdates() {
        execute("CREATE TRIGGER RejectOrder BEFORE UPDATE ON LedgerOrder BEGIN SELECT RAISE(ABORT, 'rejected'); END")
    }

    /**
     * 讀取 [MemoryLedger] 的全部訂單，讀取失敗時測試失敗
     *
     * @return 全部訂單，依訂單日期由新到舊，日期相同時依編號
     */
    private suspend fun MemoryLedger.fetchOrders() = makeOrderRepository(handle).fetchOrders().valueOrFail()

    /**
     * 以 [FeeItemInfo] 更新 [MemoryLedger] 的費用項目，寫入失敗時測試失敗
     *
     * @param originalName 原本的費用項目名稱；目前保存的內容以這個寫法當基底
     * @param edited 更新後的費用項目
     * @param onCollision 新名稱和另一個項目撞名時的處理方式，預設為 [FeeItemCollisionPolicy.REFUSE]
     * @return 寫入的結果，可能是 [FeeItemWriteOutcome.Written] 或 [FeeItemWriteOutcome.Rejected]
     */
    private suspend fun MemoryLedger.update(
        originalName: String,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy = FeeItemCollisionPolicy.REFUSE,
    ): FeeItemWriteOutcome {
        val feeItems = handle.read { LookupRecords(it).fetchFeeItems() }.valueOrFail()
        val base = feeItems.first { nameKey(it.name) == nameKey(originalName) }.copy(name = originalName)
        return lookups.updateFeeItem(base, edited, onCollision).valueOrFail()
    }

    /**
     * 以 [OrderSourceInfo] 更新 [MemoryLedger] 的訂單來源，寫入失敗時測試失敗
     *
     * @param originalName 原本的訂單來源名稱；目前保存的內容以這個寫法當基底
     * @param edited 更新後的訂單來源
     * @param onCollision 新名稱和另一個訂單來源撞名時的處理方式
     * @return 寫入的結果，可能是 [OrderSourceWriteOutcome.Written] 或 [OrderSourceWriteOutcome.Rejected]
     */
    private suspend fun MemoryLedger.update(
        originalName: String,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ): OrderSourceWriteOutcome {
        val orderSources = handle.read { LookupRecords(it).fetchOrderSources() }.valueOrFail()
        val base = orderSources.first { nameKey(it.name) == nameKey(originalName) }.copy(name = originalName)
        return lookups.updateOrderSource(base, edited, onCollision).valueOrFail()
    }

    /**
     * 五種主檔各有一筆名為 [name] 的項目，訂單來源引用同名的費用項目與付款方式
     *
     * @param name 各主檔項目的名稱
     * @return 只有上述項目的主檔
     */
    private fun makeCatalog(name: String) = LookupCatalog(
        orderSourceInfos = listOf(makeOrderSource(name)),
        categories = listOf(name),
        paymentMethods = listOf(PaymentMethodInfo(name, noFlags)),
        reconciliationStatuses = listOf(name),
        feeItems = listOf(makeFeeItem(name)),
    )

    /**
     * 建立名為 [name] 的訂單來源，收取 [feeItemName] 的費用，並接受同名的付款方式
     *
     * @param name 訂單來源與付款方式的名稱
     * @param feeItemName 收取的費用項目名稱，預設與 [name] 相同
     * @return 費用數值是 0.01 的訂單來源
     */
    private fun makeOrderSource(name: String, feeItemName: String = name) = OrderSourceInfo(
        name = name,
        fees = listOf(FeeItemValue(feeItemName, "0.01".toBigDecimal())),
        acceptedPaymentMethods = listOf(AcceptedPaymentMethod(name, fees = emptyList())),
    )

    /**
     * 每一種主檔都引用 [name] 的訂單
     *
     * @param name 主檔的名稱
     * @return 編號為 `A0001` 的訂單
     */
    private fun makeReferencingOrder(name: String) = makeOrder("A0001").copy(
        orderSource = name,
        categories = listOf(name),
        paymentMethod = name,
        reconciliationStatus = name,
        feeEntries = listOf(makeFeeEntry(name)),
    )

    /**
     * 建立引用 [name] 費用項目的訂單費用，數值是 0.01，來源為 [FeeEntryOrigin.ORDER_SOURCE]
     *
     * @param name 費用項目的名稱
     * @return 訂單的一筆費用
     */
    private fun makeFeeEntry(name: String) =
        OrderFeeEntry(makeFeeItem(name), value = "0.01".toBigDecimal(), origin = FeeEntryOrigin.ORDER_SOURCE)

    /** 名稱只差 Unicode 寫法的測試用常數 */
    private companion object {

        /** 「が」寫成一個字元，和 [DECOMPOSED_NAME] 只差 Unicode 寫法 */
        const val COMPOSED_NAME = "\u304C"

        /** 「か」加上組合用濁點，和 [COMPOSED_NAME] 只差 Unicode 寫法 */
        const val DECOMPOSED_NAME = "\u304B\u3099"
    }
}
