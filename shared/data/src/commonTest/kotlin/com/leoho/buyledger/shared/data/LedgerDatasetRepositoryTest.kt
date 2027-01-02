@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.checksum.DatasetEntity
import com.leoho.buyledger.shared.data.checksum.LedgerDataset
import com.leoho.buyledger.shared.data.checksum.makeReport
import com.leoho.buyledger.shared.data.checksum.readDataset
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.time.Instant

/** 測試 [LedgerDatasetRepository] 的整份帳本寫入與筆數 */
class LedgerDatasetRepositoryTest {

    /** 訂單來源與付款方式共用的費用，項目名稱是 `Fee`，數值是 1 */
    private val fee = FeeItemValue("Fee", BigDecimal.ONE)

    /** 每一種紀錄的筆數都不同，欄位對調時才看得出來 */
    private val dataset = LedgerDataset(
        categories = names("Category", 1),
        paymentMethods = names("Payment", 2).map { PaymentMethodInfo(it, PaymentMethodFlags(true, false)) },
        orderSources = names("Source", 3).map {
            OrderSourceInfo(it, listOf(fee), listOf(AcceptedPaymentMethod("Payment 1", listOf(fee))))
        },
        reconciliationStatuses = names("Status", 4),
        feeItems = names("Fee", 5).map(::makeFeeItem),
        campaigns = names("Campaign", 6).map { makeCampaign(it) },
        reminderLinks = names("Event", 7).map { CampaignReminderLink("C1", it, Instant.fromEpochMilliseconds(1)) },
        orders = names("Order", 8).map(::makeFullOrder),
    )

    /** [dataset] 中每一種紀錄的筆數 */
    private val counts = LedgerRecordCounts(1, 2, 3, 4, 5, 6, 7, 8)

    // spectra-scenario: shared-ledger-database / Importing the ledger
    /** 驗證匯入之後變更序號前進，這時讀得到匯入的訂單；匯入失敗時不變 */
    @Test
    fun insertAll_匯入成功與失敗_只有成功時變更序號前進() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val repository = LedgerDatasetRepository(handle)
        val initialSequence = handle.changes.sequence.value

        // When
        repository.insertAll(dataset)
        val importedSequence = handle.changes.sequence.value
        val orders = makeOrderRepository(handle).fetchOrders().valueOrFail()
        val duplicate = repository.insertAll(dataset)

        // Then
        assertEquals(initialSequence + 1, importedSequence)
        assertEquals(dataset.orders.size, orders.size)
        assertIs<InsertDatasetResult.Failed>(duplicate)
        assertEquals(importedSequence, handle.changes.sequence.value)
    }

    /** 驗證每一種紀錄都寫入，筆數可以數出來，讀回的內容算出的 checksum 與原本的相同 */
    @Test
    fun insertAll_每一種紀錄_全部寫入並可以數出筆數() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = LedgerDatasetRepository(ledger.handle)

        // When
        val result = repository.insertAll(dataset)

        // Then
        assertEquals(InsertDatasetResult.Inserted, result)
        assertEquals(counts, repository.countRecords().valueOrFail())
        val stored = ledger.handle.read { it.readDataset() }.valueOrFail()
        assertEquals(makeReport(dataset).checksum, makeReport(stored).checksum)
    }

    /** 驗證提醒以外的任何一種紀錄有重複的一筆時，指出重複那一筆的位置，而且全部都不寫入；提醒沒有唯一鍵，可以重複 */
    @Test
    fun insertAll_其中一筆重複_指出位置而且全部不寫入() = runTest {
        val cases = mapOf(
            DatasetEntity.CATEGORY to 1 to dataset.copy(categories = dataset.categories.repeated()),
            DatasetEntity.PAYMENT_METHOD to 2 to dataset.copy(paymentMethods = dataset.paymentMethods.repeated()),
            DatasetEntity.ORDER_SOURCE to 3 to dataset.copy(orderSources = dataset.orderSources.repeated()),
            DatasetEntity.RECONCILIATION_STATUS to 4 to
                dataset.copy(reconciliationStatuses = dataset.reconciliationStatuses.repeated()),
            DatasetEntity.FEE_ITEM to 5 to dataset.copy(feeItems = dataset.feeItems.repeated()),
            DatasetEntity.CAMPAIGN to 6 to dataset.copy(campaigns = dataset.campaigns.repeated()),
            DatasetEntity.ORDER to 8 to dataset.copy(orders = dataset.orders.repeated()),
        )
        for ((position, dataset) in cases) {
            // Given
            val repository = LedgerDatasetRepository(makeMemoryLedger().handle)

            // When
            val result = assertIs<InsertDatasetResult.Failed>(repository.insertAll(dataset))

            // Then
            assertEquals(DatasetPosition(position.first, position.second), result.position)
            assertIs<PersistenceFailure.SaveFailed>(result.failure)
            assertEquals(LedgerRecordCounts(0, 0, 0, 0, 0, 0, 0, 0), repository.countRecords().valueOrFail())
        }
    }

    /** 驗證訂單金額超出能保存的範圍時，失敗並指出該訂單的位置與 `chargedAmount` 欄位 */
    @Test
    fun insertAll_金額超出能保存的範圍_指出欄位() = runTest {
        // Given
        val repository = LedgerDatasetRepository(makeMemoryLedger().handle)
        val amount = "1e200".toBigDecimal()
        val orders = listOf(makeOrder("A1"), makeOrder("A2", chargedAmount = amount))

        // When
        val result = repository.insertAll(dataset.copy(orders = orders))

        // Then
        val expected = InsertDatasetResult.Failed(
            DatasetPosition(DatasetEntity.ORDER, 1),
            PersistenceFailure.UnstorableValue("LedgerOrder", "A2", "chargedAmount"),
        )
        assertEquals(expected, result)
    }

    /** 驗證資料庫已關閉時，失敗的位置是 `null`，原因是 [PersistenceFailure.DatabaseUnavailable] */
    @Test
    fun insertAll_資料庫沒有開啟_沒有位置() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        handle.close()

        // When / Then
        assertEquals(
            InsertDatasetResult.Failed(null, PersistenceFailure.DatabaseUnavailable),
            LedgerDatasetRepository(handle).insertAll(dataset),
        )
    }

    /**
     * 產生以 [prefix] 加上編號 1 到 [count] 的名稱
     *
     * @param prefix 名稱的前綴
     * @param count 名稱的數量
     * @return 依序編號的名稱，例如 `Category 1`
     */
    private fun names(prefix: String, count: Int) = (1..count).map { "$prefix $it" }

    /**
     * 在清單最後加上一筆和第一筆相同的紀錄，空清單會丟出例外
     *
     * @param T 紀錄的型別
     * @return 新的清單，長度比原本多一
     */
    private fun <T> List<T>.repeated() = this + first()

    /**
     * 複製 [LedgerDataset] 並替換指定的紀錄，沒有指定的沿用原本的內容；提醒清單沒有參數，一律沿用
     *
     * @param categories 替換的商品類別
     * @param paymentMethods 替換的付款方式
     * @param orderSources 替換的訂單來源
     * @param reconciliationStatuses 替換的對帳狀態
     * @param feeItems 替換的費用項目
     * @param campaigns 替換的開團
     * @param orders 替換的訂單
     * @return 替換後的新 [LedgerDataset]
     */
    private fun LedgerDataset.copy(
        categories: List<String> = this.categories,
        paymentMethods: List<PaymentMethodInfo> = this.paymentMethods,
        orderSources: List<OrderSourceInfo> = this.orderSources,
        reconciliationStatuses: List<String> = this.reconciliationStatuses,
        feeItems: List<FeeItemInfo> = this.feeItems,
        campaigns: List<Campaign> = this.campaigns,
        orders: List<LedgerOrder> = this.orders,
    ) = LedgerDataset(
        categories,
        paymentMethods,
        orderSources,
        reconciliationStatuses,
        feeItems,
        campaigns,
        reminderLinks,
        orders,
    )
}
