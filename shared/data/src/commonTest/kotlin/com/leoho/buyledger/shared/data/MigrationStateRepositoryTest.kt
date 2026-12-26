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
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.time.Clock
import kotlin.time.Instant
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest

/** 測試 [MigrationStateRepository] 的讀寫、清除與重做寫入 */
class MigrationStateRepositoryTest {

    /** 測試用的一筆遷移問題 */
    private val issue = MigrationIssue(
        createdAt = Instant.fromEpochMilliseconds(1_700_000_000_000),
        code = "duplicateIdentifier",
        entity = "order",
        reference = "A0001",
        detail = "id",
    )

    /** 驗證寫入、改寫與移除鍵的值之後，讀到的是最後的值，其他鍵不受影響 */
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

    // spectra-scenario: shared-ledger-database / Recording statistics
    /** 驗證寫入遷移狀態與幣別快取時變更序號不變，清空帳本之後才前進 */
    @Test
    fun changes_寫入狀態與清空帳本_只有清空時變更序號前進() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val repository = MigrationStateRepository(handle)
        val initialSequence = handle.changes.sequence.value

        // When
        repository.update(mapOf(MigrationMetaKey.IMPORT_LAST_OUTCOME to "completed")).valueOrFail()
        CurrencyMetadataRepository(handle).replaceAll(emptyList(), Instant.fromEpochMilliseconds(0)).valueOrFail()
        val sequenceAfterRecording = handle.changes.sequence.value
        repository.clearLedgerTables().valueOrFail()

        // Then
        assertEquals(initialSequence, sequenceAfterRecording)
        assertEquals(initialSequence + 1, handle.changes.sequence.value)
    }

    // spectra-scenario: shared-ledger-database / Clearing after a failed import
    /** 驗證清空帳本時，連續失敗次數與問題都保留，帳本的資料表都是空的 */
    @Test
    fun clearLedgerTables_匯入失敗之後_保留失敗次數與問題() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = MigrationStateRepository(ledger.handle)
        fillEveryTable(ledger)
        repository.update(mapOf(MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES to "2")).valueOrFail()
        repository.addIssues(listOf(issue)).valueOrFail()

        // When
        repository.clearLedgerTables().valueOrFail()

        // Then
        assertEquals("2", repository.value(MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES).valueOrFail())
        assertEquals(listOf(issue), repository.fetchIssues().valueOrFail())
        assertEquals(emptyMap(), rowCounts(ledger).filterValues { it > 0 })
    }

    // spectra-scenario: shared-ledger-database / Clearing a filled ledger
    /** 驗證清空帳本時，隨帳本清除的鍵被移除，其餘的鍵保留，訂單也一併清除 */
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
        val clearedKeys = setOf(
            MigrationMetaKey.IMPORT_COMPLETED_AT,
            MigrationMetaKey.IMPORT_SOURCE_CHECKSUM,
            MigrationMetaKey.IMPORT_APP_VERSION,
            MigrationMetaKey.IMPORT_ENTITY_COUNTS,
            MigrationMetaKey.ORDERS_MISSING_PHOTOS,
            MigrationMetaKey.SHADOW_REBUILD_PENDING,
        )
        assertEquals(MigrationMetaKey.entries - clearedKeys, remainingKeys)
        assertEquals(0, rowCounts(ledger).getValue("LedgerOrder"))
    }

    /** 驗證 [MigrationStateRepository.values] 只回傳這個版本認得的鍵 */
    @Test
    fun values_有不認得的鍵_只回傳認得的鍵() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = MigrationStateRepository(ledger.handle)
        repository.update(mapOf(MigrationMetaKey.LANDED_AT to "1")).valueOrFail()
        ledger.execute("INSERT INTO MigrationMeta VALUES ('addedLater', 'x')")

        // When / Then
        assertEquals(mapOf(MigrationMetaKey.LANDED_AT to "1"), repository.values().valueOrFail())
    }

    /** 驗證只有發現時間不同的問題不重複記錄，其餘欄位有任何一個不同就會記錄 */
    @Test
    fun addIssues_只有時間不同_不重複記錄() = runTest {
        // Given
        val repository = MigrationStateRepository(makeMemoryLedger().handle)
        val later = issue.copy(createdAt = Instant.fromEpochMilliseconds(1_800_000_000_000))
        val others = listOf(
            later.copy(code = "other"),
            later.copy(entity = "other"),
            later.copy(reference = "other"),
            later.copy(detail = "other"),
        )

        // When
        repository.addIssues(listOf(issue, later)).valueOrFail()
        repository.addIssues(listOf(later) + others).valueOrFail()

        // Then
        assertEquals(listOf(issue) + others, repository.fetchIssues().valueOrFail())
    }

    /** 驗證 [MigrationStateRepository.insertMissing] 執行兩次也只寫入一份：已有的值不變，沿用的鍵與問題不重複，這個版本不認得的鍵也帶走，不沿用的鍵不寫入 */
    @Test
    fun insertMissing_重做一次_帶走全部問題與規定的鍵而且不重複() = runTest {
        // Given
        val source = makeMemoryLedger()
        val sourceRepository = MigrationStateRepository(source.handle)
        sourceRepository.update(MigrationMetaKey.entries.associateWith { "old" }).valueOrFail()
        source.execute("INSERT INTO MigrationMeta VALUES ('addedLater', 'x')")
        val issues = List(3) { issue.copy(reference = "A$it") }
        sourceRepository.addIssues(issues).valueOrFail()
        val target = makeMemoryLedger()
        val targetRepository = MigrationStateRepository(target.handle)
        targetRepository.update(mapOf(MigrationMetaKey.IMPORT_LAST_OUTCOME to "new")).valueOrFail()
        // 前一次沒有做完時已經寫入的問題，編號和來源的第一個相同
        targetRepository.addIssues(listOf(issue.copy(code = "recordedEarlier"))).valueOrFail()

        // When
        val state = sourceRepository.fetchRetainedState().valueOrFail()
        repeat(2) { targetRepository.insertMissing(state).valueOrFail() }
        targetRepository.addIssues(listOf(issue.copy(reference = "A3"))).valueOrFail()

        // Then
        assertEquals(
            mapOf(
                MigrationMetaKey.IMPORT_LAST_OUTCOME to "new",
                MigrationMetaKey.IMPORT_CONSECUTIVE_FAILURES to "old",
                MigrationMetaKey.SHADOW_STARTED_AT to "old",
                MigrationMetaKey.SHADOW_WRITE_COUNT to "old",
                MigrationMetaKey.SHADOW_CHECK_COUNT to "old",
                MigrationMetaKey.SHADOW_MISMATCH_COUNT to "old",
                MigrationMetaKey.SHADOW_QUEUE_LOST_COUNT to "old",
                MigrationMetaKey.SHADOW_LAST_CHECK_AT to "old",
                MigrationMetaKey.SHADOW_LAST_CHECK_RESULT to "old",
                MigrationMetaKey.FORMULA_CHECK_COUNT to "old",
                MigrationMetaKey.FORMULA_MISMATCH_COUNT to "old",
                MigrationMetaKey.FORMULA_LAST_CHECK_AT to "old",
                MigrationMetaKey.ALIGNMENT_COUNT to "old",
                MigrationMetaKey.ALIGNMENT_LAST_AT to "old",
                MigrationMetaKey.ALIGNMENT_LAST_RESULT to "old",
            ),
            targetRepository.values().valueOrFail(),
        )
        assertEquals("x", target.driver.text("SELECT value FROM MigrationMeta WHERE key = 'addedLater'"))
        assertEquals(16, target.driver.rowCount("MigrationMeta"))
        assertEquals(
            listOf(issue.copy(code = "recordedEarlier")) + issues + issue.copy(reference = "A3"),
            targetRepository.fetchIssues().valueOrFail(),
        )
    }

    /** 驗證 [MigrationStateEditor.increment] 把讀不懂的計數當成 0，連續加兩次得到 1 與 2 */
    @Test
    fun edit_計數讀不懂_當成0再加一() = runTest {
        // Given
        val repository = MigrationStateRepository(makeMemoryLedger().handle)
        val key = MigrationMetaKey.SHADOW_WRITE_COUNT
        repository.update(mapOf(key to "unknown")).valueOrFail()

        // When
        val counts = repository.edit { listOf(increment(key), increment(key)) }.valueOrFail()

        // Then
        assertEquals(listOf(1, 2), counts)
        assertEquals("2", repository.value(key).valueOrFail())
    }

    /** 驗證 [MigrationStateEditor.setIfAbsent] 只在沒有值時寫入，已經有值時維持原值 */
    @Test
    fun edit_只在沒有值時寫入_已經有值時維持原值() = runTest {
        // Given
        val repository = MigrationStateRepository(makeMemoryLedger().handle)
        val key = MigrationMetaKey.SHADOW_STARTED_AT

        // When
        repository.edit { setIfAbsent(key, "1") }.valueOrFail()
        repository.edit { setIfAbsent(key, "2") }.valueOrFail()

        // Then
        assertEquals("1", repository.value(key).valueOrFail())
    }

    /** 驗證 [MigrationStateRepository.edit] 中途失敗時，計數與問題都沒有寫入 */
    @Test
    fun edit_交易中途失敗_次數與問題都沒有寫入() = runTest {
        // Given
        lateinit var driver: FailingQueryDriver
        val factory = object : DriverFactory() {
            private val base = memoryDriverFactory()

            override fun readSchemaVersion(location: LedgerStorageLocation) = base.readSchemaVersion(location)

            override fun open(location: LedgerStorageLocation) =
                FailingQueryDriver(base.open(location)).also { driver = it }
        }
        val handle = DatabaseHandle(factory, Clock.System, Dispatchers.Default)
        val temporary = TemporaryLedger()
        assertEquals(CreateDatabaseResult.Created, handle.create(temporary.location))
        // 記憶體的連線不使用目錄
        temporary.delete()
        val repository = MigrationStateRepository(handle)
        val key = MigrationMetaKey.SHADOW_WRITE_COUNT

        // When
        driver.failingSql = "SELECT MigrationIssue."
        val result = repository.edit {
            increment(key)
            addIssues(listOf(issue))
        }
        driver.failingSql = null

        // Then
        assertIs<PersistenceFailure.SaveFailed>(result.failureOrFail())
        assertEquals(1, driver.failureCount)
        assertNull(repository.value(key).valueOrFail())
        assertEquals(emptyList(), repository.fetchIssues().valueOrFail())
        handle.close()
    }

    /**
     * 每張帳本表至少寫入一列
     *
     * @param ledger 要寫入測試資料的帳本
     */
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

    /**
     * 帳本表的列數；表名從資料庫讀出，新增的表不會漏掉
     *
     * @param ledger 要計數的帳本
     * @return 以表名為鍵的列數，不含 `CurrencyMetadata`、`MigrationIssue` 與 `MigrationMeta`
     */
    private fun rowCounts(ledger: MemoryLedger): Map<String, Long> {
        val nonLedgerTables = setOf("CurrencyMetadata", "MigrationIssue", "MigrationMeta")
        return ledger.driver.tableNames().filterNot { it in nonLedgerTables }.associateWith(ledger.driver::rowCount)
    }
}
