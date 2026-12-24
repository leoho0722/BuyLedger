package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlinx.coroutines.test.runTest

class ConstraintViolationTest {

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
