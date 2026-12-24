package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.test.runTest

/** [PersistenceFailure.diagnosticCode] 的測試 */
class DiagnosticCodeTest {

    /** 驗證各種失敗的診斷代碼只有 SQLite 代碼、例外的類別名稱或固定代碼，不含例外的訊息 */
    @Test
    fun diagnosticCode_各種失敗_只有代碼而沒有例外的訊息() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        handle.write { OrderRecords(it).insert(makeOrder("A1")) }.valueOrFail()
        val constraintFailure = handle.write { OrderRecords(it).insert(makeOrder("A1")) }.failureOrFail()
        val readFailure = handle.read<Unit> { error("/path/to/file") }.failureOrFail()
        handle.close()
        val closedFailure = handle.read { }.failureOrFail()

        // When
        val codes = listOf(constraintFailure, readFailure, closedFailure).map { it.diagnosticCode }

        // Then
        assertEquals(listOf("SQLITE_CONSTRAINT", "IllegalStateException", "databaseUnavailable"), codes)
    }
}
