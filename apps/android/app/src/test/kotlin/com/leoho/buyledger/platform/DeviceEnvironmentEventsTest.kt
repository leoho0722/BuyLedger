@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.platform

import androidx.lifecycle.Lifecycle
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvent
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventEmitter
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.count
import kotlinx.coroutines.flow.emptyFlow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試裝置的環境改變時通知共用模組 */
class DeviceEnvironmentEventsTest {

    /** 驗證更改時區時送出時間變更，收到時曆法已經是新的時區；開始收聽時不送出 */
    @Test
    fun observe_執行中更改時區_送出時間變更而且讀到新的時區() = runTest {
        // Given
        val timeZone = MutableStateFlow(ZoneId.of("Asia/Taipei"))
        val emitter = RecordingEmitter(DeviceCalendarSource(timeZone, firstWeekday = { 1 }))
        val events = DeviceEnvironmentEvents(timeZone, foregroundReturns = emptyFlow(), clockChanges = emptyFlow())
        val observation = launch { events.observe(emitter) }
        runCurrent()
        val eventsBeforeChange = emitter.events.toList()

        // When
        timeZone.value = ZoneId.of("Asia/Tokyo")
        runCurrent()

        // Then
        assertEquals(emptyList(), eventsBeforeChange)
        assertEquals(listOf(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE to "Asia/Tokyo"), emitter.events)
        observation.cancel()
    }

    /** 驗證回到前景時送出前景事件，跨日或校時時送出時間變更 */
    @Test
    fun observe_回到前景與校時_各送出對應的事件() = runTest {
        // Given
        val timeZone = MutableStateFlow(ZoneId.of("Asia/Taipei"))
        val emitter = RecordingEmitter(DeviceCalendarSource(timeZone, firstWeekday = { 1 }))
        val foregroundReturns = MutableSharedFlow<Unit>()
        val clockChanges = MutableSharedFlow<Unit>()
        val observation = launch {
            DeviceEnvironmentEvents(timeZone, foregroundReturns, clockChanges).observe(emitter)
        }
        runCurrent()

        // When
        foregroundReturns.emit(Unit)
        runCurrent()
        clockChanges.emit(Unit)
        runCurrent()

        // Then
        val expected = listOf(AppEnvironmentEvent.FOREGROUND, AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE)
        assertEquals(expected, emitter.events.map { it.first })
        observation.cancel()
    }

    /** 驗證開啟 App 與短暫失去焦點都不算，只有進入背景之後再回來才算一次 */
    @Test
    fun returnsToForeground_開啟後進出背景兩次_只算回來的兩次() = runTest {
        // Given
        val opening = arrayOf(Lifecycle.Event.ON_CREATE, Lifecycle.Event.ON_START, Lifecycle.Event.ON_RESUME)
        val losingFocus = arrayOf(Lifecycle.Event.ON_PAUSE, Lifecycle.Event.ON_RESUME)
        val roundTrip = arrayOf(
            Lifecycle.Event.ON_PAUSE,
            Lifecycle.Event.ON_STOP,
            Lifecycle.Event.ON_START,
            Lifecycle.Event.ON_RESUME,
        )

        // When
        val countBeforeBackground = flowOf(*opening, *losingFocus).returnsToForeground().count()
        val countAfterTwoReturns = flowOf(*opening, *losingFocus, *roundTrip, *roundTrip).returnsToForeground().count()

        // Then
        assertEquals(0, countBeforeBackground)
        assertEquals(2, countAfterTwoReturns)
    }
}

/**
 * 記下每個事件與收到時的時區
 *
 * @property calendar 共用模組收到事件後讀取的曆法
 */
private class RecordingEmitter(private val calendar: DeviceCalendarSource) : AppEnvironmentEventEmitter {

    /** 收到的事件與當時的時區 */
    val events = mutableListOf<Pair<AppEnvironmentEvent, String>>()

    /**
     * 記下事件
     *
     * @param event 發生的事件
     */
    override fun emit(event: AppEnvironmentEvent) {
        events += event to calendar.current().timeZoneId
    }
}
