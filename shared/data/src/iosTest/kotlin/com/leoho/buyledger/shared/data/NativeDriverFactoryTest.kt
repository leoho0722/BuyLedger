@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.time.Clock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest

class NativeDriverFactoryTest {

    private val ledger = TemporaryLedger()

    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    @Test
    fun open_文字含有NUL字元_寫入失敗而不是截斷() = runTest {
        // Given
        val handle = DatabaseHandle(NativeDriverFactory(), Clock.System, Dispatchers.Default)
        handle.create(ledger.location)

        // When
        val failure = handle.write { OrderRecords(it).insert(makeOrder("A1").copy(notes = "a\u0000b")) }.failureOrFail()

        // Then
        assertIs<PersistenceFailure.SaveFailed>(failure)
        assertEquals(emptyList(), handle.read { OrderRecords(it).fetchAll() }.valueOrFail())
        handle.close()
    }
}
