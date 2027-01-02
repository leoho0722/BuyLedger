package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import com.leoho.buyledger.shared.parity.NaturalAsciiCollator
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs

/** 測試 [LookupRepository] 的更新和呼叫端看到的內容不同時，不寫入也不新增 */
class LookupBaseCheckTest {

    /** 訂單來源收取的費用項目 */
    private val feeItem = makeFeeItem("Fee")

    /** 付款方式額外收取的費用項目 */
    private val extraFeeItem = makeFeeItem("Extra")

    /** 無卡付款的付款方式 */
    private val cardlessMethod =
        PaymentMethodInfo("Cardless", PaymentMethodFlags(isCardless = true, isBankTransfer = false))

    /** 有費用與付款方式的訂單來源 */
    private val source = OrderSourceInfo(
        name = "Shop",
        fees = listOf(FeeItemValue("Fee", "0.01".toBigDecimal())),
        acceptedPaymentMethods = listOf(
            AcceptedPaymentMethod("Cardless", listOf(FeeItemValue("Extra", "0.02".toBigDecimal()))),
        ),
    )

    /** 驗證基底和資料庫相同時，四種更新都寫入 */
    @Test
    fun updateFeeItem與其他更新_基底相同_寫入() = runTest {
        // Given
        val repository = makeSeededRepository(makeMemoryLedger())
        val editedFee = feeItem.copy(appliesToNewOrders = false)

        // When
        val feeOutcome = repository.updateFeeItem(feeItem, editedFee, FeeItemCollisionPolicy.REFUSE).valueOrFail()
        val sourceOutcome = repository
            .updateOrderSource(source, source.copy(fees = emptyList()), OrderSourceCollisionPolicy.REFUSE)
            .valueOrFail()
        val cardlessOutcome = repository
            .applyPaymentMethodEdit(cardlessMethod, "Bank", cardlessMethod.flags)
            .valueOrFail()
        val renameOutcome = repository
            .renameItem(LookupManagedKind.CATEGORY, LookupItemRename("Snacks", "Food"))
            .valueOrFail()

        // Then
        assertIs<FeeItemWriteOutcome.Written>(feeOutcome)
        assertIs<OrderSourceWriteOutcome.Written>(sourceOutcome)
        assertIs<PaymentMethodEditResult.Written>(cardlessOutcome)
        assertIs<LookupRenameOutcome.Written>(renameOutcome)
    }

    /** 驗證費用項目的基底任一欄位和資料庫不同時回報衝突，主檔與變更序號都不變 */
    @Test
    fun updateFeeItem_基底有一個欄位不同_回報衝突且不寫入() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeSeededRepository(ledger)
        val catalog = repository.fetchCatalog().catalog
        val initialSequence = ledger.handle.changes.sequence.value
        val bases = listOf(
            "calculation" to feeItem.copy(calculation = FeeCalculation.FIXED_AMOUNT),
            "rateBase" to feeItem.copy(rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT),
            "rounding" to feeItem.copy(rounding = FeeRounding.ROUND_DOWN),
            "defaultValue" to feeItem.copy(defaultValue = "0.051".toBigDecimal()),
            "appliesToNewOrders" to feeItem.copy(appliesToNewOrders = false),
        )

        for ((field, base) in bases) {
            // When
            val edited = feeItem.copy(name = "New")
            val outcome = repository.updateFeeItem(base, edited, FeeItemCollisionPolicy.REFUSE).valueOrFail()

            // Then
            assertEquals(FeeItemWriteOutcome.Conflict(feeItem), outcome, field)
        }
        assertEquals((fieldNames(feeItem.toRawFeeItem()) - "name").toSet(), bases.map { it.first }.toSet())
        assertEquals(catalog, repository.fetchCatalog().catalog)
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    /** 驗證訂單來源的基底任一項設定和資料庫不同時回報衝突，主檔與變更序號都不變 */
    @Test
    fun updateOrderSource_基底有一項設定不同_回報衝突且不寫入() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeSeededRepository(ledger)
        val catalog = repository.fetchCatalog().catalog
        val initialSequence = ledger.handle.changes.sequence.value
        val fee = source.fees.single()
        val method = source.acceptedPaymentMethods.single()
        val methodFee = method.fees.single()
        val bases = listOf(
            source.copy(fees = emptyList()),
            source.copy(fees = listOf(fee.copy(feeItemName = "Extra"))),
            source.copy(fees = listOf(fee.copy(value = "0.011".toBigDecimal()))),
            source.copy(acceptedPaymentMethods = emptyList()),
            source.copy(acceptedPaymentMethods = listOf(method.copy(paymentMethodName = "Other"))),
            source.copy(acceptedPaymentMethods = listOf(method.copy(fees = emptyList()))),
            source.copy(
                acceptedPaymentMethods = listOf(
                    method.copy(fees = listOf(methodFee.copy(value = "0.021".toBigDecimal()))),
                ),
            ),
        )

        for (base in bases) {
            // When
            val edited = source.copy(name = "New")
            val outcome = repository.updateOrderSource(base, edited, OrderSourceCollisionPolicy.REFUSE).valueOrFail()

            // Then
            assertEquals(OrderSourceWriteOutcome.Conflict(source), outcome, "$base")
        }
        assertEquals(catalog, repository.fetchCatalog().catalog)
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    /** 驗證付款方式的基底分類和資料庫不同時回報衝突，主檔與變更序號都不變 */
    @Test
    fun applyPaymentMethodEdit_基底的分類不同_回報衝突且不寫入() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeSeededRepository(ledger)
        val catalog = repository.fetchCatalog().catalog
        val initialSequence = ledger.handle.changes.sequence.value
        val bases = listOf(
            "isCardless" to cardlessMethod.copy(flags = PaymentMethodFlags(isCardless = false, isBankTransfer = false)),
            "isBankTransfer" to
                cardlessMethod.copy(flags = PaymentMethodFlags(isCardless = true, isBankTransfer = true)),
        )

        for ((field, base) in bases) {
            // When
            val outcome = repository.applyPaymentMethodEdit(base, "New", cardlessMethod.flags).valueOrFail()

            // Then
            assertEquals(PaymentMethodEditResult.Conflict(cardlessMethod), outcome, field)
        }
        assertEquals((fieldNames(cardlessMethod.toRawPaymentMethod()) - "name").toSet(), bases.map { it.first }.toSet())
        assertEquals(catalog, repository.fetchCatalog().catalog)
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    // spectra-scenario: shared-ledger-database / Updating a fee item that was removed
    /** 驗證原本的項目已刪除時回報沒有目前內容的衝突，也不重新新增 */
    @Test
    fun updateFeeItem與其他更新_項目已刪除_回報衝突且不新增() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeSeededRepository(ledger)
        repository.removeItem(LookupKind.ORDER_SOURCE, "Shop").valueOrFail()
        repository.removeItem(LookupKind.PAYMENT_METHOD, "Cardless").valueOrFail()
        repository.removeFeeItem("Fee").valueOrFail()
        val catalog = repository.fetchCatalog().catalog
        val initialSequence = ledger.handle.changes.sequence.value

        // When
        val feeOutcome = repository.updateFeeItem(feeItem, feeItem, FeeItemCollisionPolicy.REFUSE).valueOrFail()
        val sourceOutcome = repository
            .updateOrderSource(source, source, OrderSourceCollisionPolicy.MERGE)
            .valueOrFail()
        val cardlessOutcome = repository
            .applyPaymentMethodEdit(cardlessMethod, "Cardless", cardlessMethod.flags)
            .valueOrFail()

        // Then
        assertEquals(FeeItemWriteOutcome.Conflict(current = null), feeOutcome)
        assertEquals(OrderSourceWriteOutcome.Conflict(current = null), sourceOutcome)
        assertEquals(PaymentMethodEditResult.Conflict(current = null), cardlessOutcome)
        assertEquals(catalog, repository.fetchCatalog().catalog)
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    // spectra-scenario: shared-ledger-database / Renaming a category that was renamed elsewhere
    /** 驗證原本的名稱已在別處改名時回報衝突，不新增新名稱 */
    @Test
    fun renameItem_名稱已經在別處改名_回報衝突且不寫入() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeSeededRepository(ledger)
        LookupManagedKind.entries.forEach {
            val name = if (it == LookupManagedKind.CATEGORY) "Snacks" else "Done"
            repository.renameItem(it, LookupItemRename(name, "Food")).valueOrFail()
        }
        val initialSequence = ledger.handle.changes.sequence.value

        // When
        val outcomes = listOf(
            repository.renameItem(LookupManagedKind.CATEGORY, LookupItemRename("Snacks", "Sweets")).valueOrFail(),
            repository
                .renameItem(LookupManagedKind.RECONCILIATION_STATUS, LookupItemRename("Done", "Sweets"))
                .valueOrFail(),
        )

        // Then
        val catalog = repository.fetchCatalog().catalog
        assertEquals(List(2) { LookupRenameOutcome.Conflict }, outcomes)
        assertEquals(listOf("Food"), catalog.categories)
        assertEquals(listOf("Food"), catalog.reconciliationStatuses)
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    /** 驗證基底的數值只差尾端的 0 時視為沒有改過 */
    @Test
    fun updateFeeItem_基底的數值寫法不同_寫入() = runTest {
        // Given
        val repository = makeSeededRepository(makeMemoryLedger())
        val base = feeItem.copy(defaultValue = "0.050".toBigDecimal())

        // When
        val outcome = repository
            .updateFeeItem(base, feeItem.copy(appliesToNewOrders = false), FeeItemCollisionPolicy.REFUSE)
            .valueOrFail()

        // Then
        assertIs<FeeItemWriteOutcome.Written>(outcome)
    }

    /**
     * 寫入測試用的主檔，建立讀寫它的 repository
     *
     * @param ledger 空的帳本
     * @return 使用 [ledger] 的 [LookupRepository]
     */
    private suspend fun makeSeededRepository(ledger: MemoryLedger): LookupRepository {
        val seeded = LookupCatalog(
            orderSourceInfos = listOf(source),
            categories = listOf("Snacks"),
            paymentMethods = listOf(cardlessMethod),
            reconciliationStatuses = listOf("Done"),
            feeItems = listOf(extraFeeItem, feeItem),
        )
        ledger.handle
            .write { database ->
                val records = LookupRecords(database)
                seeded.orderSourceInfos.forEach(records::insert)
                seeded.categories.forEach(records::insertCategory)
                seeded.paymentMethods.forEach(records::insert)
                seeded.reconciliationStatuses.forEach(records::insertReconciliationStatus)
                seeded.feeItems.forEach(records::insert)
            }.valueOrFail()
        return makeLookupRepository(ledger.handle, NaturalAsciiCollator())
    }
}
