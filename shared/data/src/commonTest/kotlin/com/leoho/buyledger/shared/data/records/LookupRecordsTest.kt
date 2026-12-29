package com.leoho.buyledger.shared.data.records

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.failureOrFail
import com.leoho.buyledger.shared.data.makeMemoryLedger
import com.leoho.buyledger.shared.data.valueOrFail
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs

/** 主檔紀錄的寫入與讀出，以記憶體資料庫執行 */
class LookupRecordsTest {

    /** 驗證各種主檔寫入後讀回的內容相同，且依名稱的位元組順序排列 */
    @Test
    fun insert_各種主檔_讀回的內容相同且依名稱的位元組排序() = runTest {
        // Given
        val names = listOf("b", "B", "a")
        val paymentMethods = names.mapIndexed { index, name ->
            PaymentMethodInfo(name, PaymentMethodFlags(isCardless = index == 0, isBankTransfer = index == 1))
        }
        val feeItems = names.mapIndexed { index, name ->
            FeeItemInfo(
                name = name,
                calculation = FeeCalculation.entries[index % 2],
                rateBase = FeeRateBase.entries[(index + 1) % 2],
                rounding = FeeRounding.entries[index],
                defaultValue = "$index.25".toBigDecimal(),
                appliesToNewOrders = index == 2,
            )
        }
        val ledger = makeMemoryLedger()

        // When
        ledger.handle
            .write { database ->
                LookupRecords(database).apply {
                    names.forEach(::insertCategory)
                    names.forEach(::insertReconciliationStatus)
                    paymentMethods.forEach(::insert)
                    feeItems.forEach(::insert)
                }
            }.valueOrFail()

        // Then
        ledger.handle
            .read { database ->
                LookupRecords(database).apply {
                    assertEquals(listOf("B", "a", "b"), fetchCategories())
                    assertEquals(listOf("B", "a", "b"), fetchReconciliationStatuses())
                    assertEquals(paymentMethods.sortedBy { it.name }, fetchPaymentMethods())
                    assertEquals(feeItems.sortedBy { it.name }, fetchFeeItems())
                }
            }.valueOrFail()
    }

    /** 驗證訂單來源的費用與付款方式讀回的內容與順序相同 */
    @Test
    fun insert_訂單來源有費用與付款方式_讀回的內容與順序相同() = runTest {
        // Given：付款方式的費用數量各不相同，其中一種沒有費用
        val sources = listOf(
            OrderSourceInfo(
                name = "Shop",
                fees = listOf(FeeItemValue("Fee 2", 5.toBigDecimal()), FeeItemValue("Fee 1", "0.02".toBigDecimal())),
                acceptedPaymentMethods = listOf(
                    AcceptedPaymentMethod(
                        "Card",
                        listOf(FeeItemValue("Fee 3", BigDecimal.ONE), FeeItemValue("Fee 1", BigDecimal.ZERO)),
                    ),
                    AcceptedPaymentMethod("ATM", emptyList()),
                    AcceptedPaymentMethod("Bank", listOf(FeeItemValue("Fee 2", BigDecimal.TEN))),
                ),
            ),
            OrderSourceInfo(name = "Web", fees = emptyList(), acceptedPaymentMethods = emptyList()),
        )
        val ledger = makeMemoryLedger()

        // When
        ledger.handle.write { database -> sources.forEach(LookupRecords(database)::insert) }.valueOrFail()

        // Then
        assertEquals(sources, ledger.handle.read { LookupRecords(it).fetchOrderSources() }.valueOrFail())
    }

    /** 驗證名稱完全相同的主檔寫入失敗，而且沒有留下任何資料 */
    @Test
    fun insert_名稱完全相同_失敗() = runTest {
        // Given
        val ledger = makeMemoryLedger()

        // When
        val failure = ledger.handle
            .write { database ->
                repeat(2) { LookupRecords(database).insertCategory("Item") }
            }.failureOrFail()

        // Then
        assertIs<PersistenceFailure.SaveFailed>(failure)
        assertEquals(emptyList(), ledger.handle.read { LookupRecords(it).fetchCategories() }.valueOrFail())
    }

    /** 驗證費用的數值讀不懂時，回傳帶有名稱與欄位的 [PersistenceFailure.DataCorruption] */
    @Test
    fun fetch_費用的數值讀不懂_回傳帶名稱與欄位的資料毀損() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val fee = FeeItemValue("Fee", BigDecimal.ONE)
        ledger.handle
            .write { database ->
                LookupRecords(database).insert(
                    OrderSourceInfo("Shop", listOf(fee), listOf(AcceptedPaymentMethod("Card", listOf(fee)))),
                )
            }.valueOrFail()
        ledger.execute("UPDATE OrderSourceAcceptedPaymentMethodFee SET value = 'x'")

        // When
        val failure = ledger.handle.read { LookupRecords(it).fetchOrderSources() }.failureOrFail()

        // Then
        assertEquals(PersistenceFailure.DataCorruption("OrderSourceAcceptedPaymentMethodFee", "Shop", "value"), failure)
    }
}
