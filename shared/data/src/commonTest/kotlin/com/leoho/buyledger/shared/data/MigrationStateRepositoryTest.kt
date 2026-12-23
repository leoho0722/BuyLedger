@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.time.Instant
import kotlinx.coroutines.test.runTest

class MigrationStateRepositoryTest {

    private val issue = MigrationIssue(
        createdAt = Instant.fromEpochMilliseconds(1_700_000_000_000),
        code = "duplicateIdentifier",
        entity = "order",
        reference = "A0001",
        detail = "id",
    )

    @Test
    fun update_寫入改寫與移除_讀到最後的值() = runTest {
        // Given
        val repository = MigrationStateRepository(makeMemoryLedger().handle)
        val key = MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES

        // When
        val initial = repository.value(key).valueOrFail()
        repository.update(mapOf(key to "1", MigrationMetaKey.IMPORT_LAST_OUTCOME to "failed")).valueOrFail()
        repository.update(mapOf(key to "2")).valueOrFail()
        val updated = repository.value(key).valueOrFail()
        repository.update(mapOf(key to null)).valueOrFail()

        // Then
        assertNull(initial)
        assertEquals("2", updated)
        assertNull(repository.value(key).valueOrFail())
        assertEquals("failed", repository.value(MigrationMetaKey.IMPORT_LAST_OUTCOME).valueOrFail())
    }

    // spectra-scenario: shared-ledger-database / Clearing after a failed import
    @Test
    fun clearLedgerTables_匯入失敗之後_保留失敗次數與問題() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = MigrationStateRepository(ledger.handle)
        fillEveryTable(ledger)
        repository.update(mapOf(MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES to "2")).valueOrFail()
        repository.addIssue(issue).valueOrFail()

        // When
        repository.clearLedgerTables().valueOrFail()

        // Then
        assertEquals("2", repository.value(MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES).valueOrFail())
        assertEquals(listOf(issue), repository.fetchIssues().valueOrFail())
        assertEquals(emptyMap(), rowCounts(ledger).filterValues { it > 0 })
    }

    // spectra-scenario: shared-ledger-database / Clearing a filled ledger
    @Test
    fun clearLedgerTables_匯入完成之後_移除完成標記() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = MigrationStateRepository(ledger.handle)
        fillEveryTable(ledger)
        repository.update(MigrationMetaKey.entries.associateWith { "1" }).valueOrFail()

        // When
        repository.clearLedgerTables().valueOrFail()

        // Then
        val remainingKeys = MigrationMetaKey.entries.filter { repository.value(it).valueOrFail() != null }
        assertEquals(
            listOf(MigrationMetaKey.IMPORT_LAST_OUTCOME, MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES),
            remainingKeys,
        )
        assertEquals(0, rowCounts(ledger).getValue("LedgerOrder"))
    }

    /** 每張帳本表至少寫入一列 */
    private suspend fun fillEveryTable(ledger: MemoryLedger) {
        val fee = FeeItemValue("Fee", BigDecimal.ONE)
        ledger.handle.write { database ->
            OrderRecords(database).insert(makeFullOrder("A1"))
            CampaignRecords(database).apply {
                insert(makeCampaign("C1"))
                insert(CampaignReminderLink("C1", "event", Instant.fromEpochMilliseconds(1)))
            }
            LookupRecords(database).apply {
                insertCategory("Category")
                insert(PaymentMethodInfo("Cash", PaymentMethodFlags(isCardless = false, isBankTransfer = false)))
                insertReconciliationStatus("Done")
                insert(makeFeeItem("Fee"))
                insert(OrderSourceInfo("Shop", listOf(fee), listOf(AcceptedPaymentMethod("Cash", listOf(fee)))))
            }
        }.valueOrFail()
        assertEquals(emptyMap(), rowCounts(ledger).filterValues { it == 0L }, "有帳本表沒有寫入測試資料")
    }

    /** 帳本表的列數；表名從資料庫讀出，新增的表不會漏掉 */
    private fun rowCounts(ledger: MemoryLedger): Map<String, Long> {
        val nonLedgerTables = setOf("CurrencyMetadata", "MigrationIssue", "MigrationMeta")
        return ledger.driver.tableNames().filterNot { it in nonLedgerTables }.associateWith(ledger.driver::rowCount)
    }
}
