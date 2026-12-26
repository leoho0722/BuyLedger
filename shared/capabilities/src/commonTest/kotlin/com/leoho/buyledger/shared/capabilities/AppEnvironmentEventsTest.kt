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

/** 測試 [environmentEvents] 把平台事件包成的串流 */
class AppEnvironmentEventsTest {

    /** 驗證事件依送出的順序交付，平台返回時串流結束 */
    @Test
    fun environmentEvents_平台送完返回_依序交付後結束() = runTest {
        // Given
        val platform = FakeAppEnvironmentEvents()
        val expected = listOf(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE, AppEnvironmentEvent.FOREGROUND)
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
        val platform = FakeAppEnvironmentEvents()
        platform.source.trySend(AppEnvironmentEvent.FOREGROUND)
        platform.source.close(IllegalStateException("error"))

        // When
        val events = platform.environmentEvents().toList()

        // Then
        assertEquals(listOf(AppEnvironmentEvent.FOREGROUND), events)
    }

    /** 驗證收集端取消時平台收到取消，之後送出的事件不交付 */
    @Test
    fun environmentEvents_收集端取消_平台收到取消且不再交付() = runTest {
        // Given
        val platform = FakeAppEnvironmentEvents()
        val events = mutableListOf<AppEnvironmentEvent>()
        val job = launch { platform.environmentEvents().toList(events) }
        platform.source.trySend(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE)
        runCurrent()

        // When
        job.cancelAndJoin()

        // Then
        assertTrue(platform.isCancelled)
        assertEquals(listOf(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE), events)
    }
}
