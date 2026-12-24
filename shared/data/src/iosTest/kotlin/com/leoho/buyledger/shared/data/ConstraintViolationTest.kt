package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlinx.coroutines.test.runTest

/** [PersistenceFailure.SaveFailed.isConstraintViolation] 的測試 */
class ConstraintViolationTest {

    /** 驗證只有編號重複造成的寫入失敗會被判定為違反限制，其他失敗不會 */
    @Test
    fun isConstraintViolation_編號重複與其他失敗_只有前者成立() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        handle.write { OrderRecords(it).insert(makeOrder("A1")) }.valueOrFail()

        // When
        val failures = listOf(
            handle.write { OrderRecords(it).insert(makeOrder("A1")) },
            handle.write { error("無法寫入") },
        ).map { assertIs<PersistenceFailure.SaveFailed>(it.failureOrFail()) }

        // Then
        assertEquals(listOf(true, false), failures.map { it.isConstraintViolation })
    }
}
