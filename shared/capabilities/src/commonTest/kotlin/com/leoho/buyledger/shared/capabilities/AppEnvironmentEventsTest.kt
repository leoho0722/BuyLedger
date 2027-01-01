@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試 [environmentEvents] 把平台事件包成的串流 */
class AppEnvironmentEventsTest {

    /** 驗證平台回報的每次變化都交付，平台返回時串流結束 */
    @Test
    fun environmentEvents_平台送完返回_每次都交付後結束() = runTest {
        // Given
        val platform = MockAppEnvironmentEvents()
        val expected = listOf(Unit, Unit)
        expected.forEach { platform.source.trySend(it) }
        platform.source.close()

        // When
        val events = platform.environmentEvents().toList()

        // Then
        assertEquals(expected, events)
    }

    /** 驗證平台丟出錯誤時已送出的事件照常交付，串流正常結束 */
    @Test
    fun environmentEvents_平台丟出錯誤_串流正常結束() = runTest {
        // Given
        val platform = MockAppEnvironmentEvents()
        platform.source.trySend(Unit)
        platform.source.close(IllegalStateException("error"))

        // When
        val events = platform.environmentEvents().toList()

        // Then
        assertEquals(listOf(Unit), events)
    }

    /** 驗證收集端取消時平台收到取消，之後送出的事件不交付 */
    @Test
    fun environmentEvents_收集端取消_平台收到取消且不再交付() = runTest {
        // Given
        val platform = MockAppEnvironmentEvents()
        val events = mutableListOf<Unit>()
        val job = launch { platform.environmentEvents().toList(events) }
        platform.source.trySend(Unit)
        runCurrent()

        // When
        job.cancelAndJoin()

        // Then
        assertTrue(platform.isCancelled)
        assertEquals(listOf(Unit), events)
    }
}
