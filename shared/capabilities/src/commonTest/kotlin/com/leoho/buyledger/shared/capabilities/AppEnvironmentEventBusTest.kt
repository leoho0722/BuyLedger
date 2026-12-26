@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試 [AppEnvironmentEventBus] 的訂閱與轉送 */
class AppEnvironmentEventBusTest {

    /** 驗證只訂閱平台一次，每個收集者都收到同樣的事件 */
    @Test
    fun events_兩個收集者_只訂閱一次且都收到() = runTest {
        // Given
        val platform = FakeAppEnvironmentEvents()
        val bus = AppEnvironmentEventBus(platform, backgroundScope)
        val first = mutableListOf<AppEnvironmentEvent>()
        val second = mutableListOf<AppEnvironmentEvent>()
        backgroundScope.launch { bus.events.collect { first += it } }
        backgroundScope.launch { bus.events.collect { second += it } }
        runCurrent()

        // When
        platform.source.trySend(AppEnvironmentEvent.FOREGROUND)
        platform.source.trySend(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE)
        runCurrent()

        // Then
        val expected = listOf(AppEnvironmentEvent.FOREGROUND, AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE)
        assertEquals(1, platform.observeCount)
        assertEquals(expected, first)
        assertEquals(expected, second)
    }

    /** 驗證平台自行返回或丟出錯誤後不重新訂閱，收集者繼續等待 */
    @Test
    fun events_平台結束觀察_不重新訂閱且收集者不結束() = runTest {
        for (cause in listOf(null, IllegalStateException("error"))) {
            // Given
            val platform = FakeAppEnvironmentEvents()
            val bus = AppEnvironmentEventBus(platform, backgroundScope)
            val collector = backgroundScope.launch { bus.events.collect {} }
            runCurrent()

            // When
            platform.source.close(cause)
            runCurrent()

            // Then
            assertEquals(1, platform.observeCount)
            assertTrue(collector.isActive)
        }
    }
}
