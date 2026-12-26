@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試 [externalChanges] 把平台通知包成的串流 */
class PreferenceStorageTest {

    /** 驗證收到通知，平台返回時串流結束 */
    @Test
    fun externalChanges_平台回報後返回_交付後結束() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        storage.externalSignals.trySend(Unit)
        storage.externalSignals.close()

        // When
        val changes = storage.externalChanges().toList()

        // Then
        assertEquals(listOf(Unit), changes)
    }

    /** 驗證平台丟出錯誤時已回報的通知照常交付，串流正常結束 */
    @Test
    fun externalChanges_平台丟出錯誤_串流正常結束() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        storage.externalSignals.trySend(Unit)
        storage.externalSignals.close(IllegalStateException("error"))

        // When
        val changes = storage.externalChanges().toList()

        // Then
        assertEquals(listOf(Unit), changes)
    }

    /** 驗證收集端取消時平台收到取消，之後回報的通知不交付 */
    @Test
    fun externalChanges_收集端取消_平台收到取消且不再交付() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        val changes = mutableListOf<Unit>()
        val job = launch { storage.externalChanges().toList(changes) }
        storage.externalSignals.trySend(Unit)
        runCurrent()

        // When
        job.cancelAndJoin()

        // Then
        assertTrue(storage.isObservationCancelled)
        assertEquals(listOf(Unit), changes)
    }
}
