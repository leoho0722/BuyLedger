package com.leoho.buyledger.testing

import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvent
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventEmitter
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import java.time.ZoneId
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotSame
import kotlin.test.assertSame
import kotlin.time.Duration.Companion.seconds

/** 測試裝置測試使用的行程和裝置上的 App 隔離 */
class TestInstallationTest {

    /** 受測 App 的行程 */
    private val application =
        InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as TestBuyLedgerApplication

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("TestInstallationTest")

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        installation.delete()
    }

    /** 驗證只有執行中的行程才提供物件，開始之前與結束之後都丟出錯誤，不會退回裝置上的帳本 */
    @Test
    fun dependencies_沒有執行中的行程_丟出錯誤() {
        // When
        val failureBeforeStart = runCatching { application.dependencies }.exceptionOrNull()
        val process = installation.start(overrides = { withFakePlatform() })
        val running = application.dependencies
        installation.stop()

        // Then
        assertEquals(IllegalStateException::class, failureBeforeStart?.let { it::class })
        assertSame(process.dependencies, running)
        assertFailsWith<IllegalStateException> { application.dependencies }
    }

    /** 驗證時區只設定一次，畫面與共用模組就讀到同一個 */
    @Test
    fun timeZone_開始與更改之後_畫面與共用模組相同() {
        // Given
        val process = installation.start(overrides = { withFakePlatform() })
        val readTimeZones = {
            listOf(
                process.dependencies.timeZone.value.id,
                process.bindings.device.calendar
                    .current()
                    .timeZoneId,
            )
        }

        // When
        val original = readTimeZones()
        process.timeZone.value = ZoneId.of("America/New_York")
        val changed = readTimeZones()

        // Then
        assertEquals(listOf("Asia/Taipei", "Asia/Taipei"), original)
        assertEquals(listOf("America/New_York", "America/New_York"), changed)
    }

    // spectra-scenario: android-app / The shared modules receive the change
    /** 驗證更改時區時，共用模組收到重新計算日期的通知，這時日曆已經是新的時區 */
    @Test
    fun timeZone_開始收聽後更改_共用模組收到通知(): Unit = runBlocking {
        // Given
        val process = installation.start(overrides = { withFakePlatform() })
        val events = Channel<AppEnvironmentEvent>(Channel.UNLIMITED)
        val emitter = object : AppEnvironmentEventEmitter {
            override fun emit(event: AppEnvironmentEvent) {
                events.trySend(event)
            }
        }
        val observation = launch(Dispatchers.Unconfined) {
            process.bindings.device.environmentEvents
                .observe(emitter)
        }

        // When
        process.timeZone.value = ZoneId.of("America/New_York")
        val event = withTimeout(5.seconds) { events.receive() }
        val calendarTimeZone = process.bindings.device.calendar
            .current()
            .timeZoneId
        observation.cancel()

        // Then
        assertEquals(AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE, event)
        assertEquals("America/New_York", calendarTimeZone)
    }

    /** 驗證重新啟動之後使用同一組替身與現在時間，時區是結束時的時區 */
    @Test
    fun restart_更改過時區_替身與時間相同而且時區是更改後的() {
        // Given
        val preferences = FakePreferences()
        val process = installation.start(
            overrides = { withFakePlatform(preferences = preferences) },
            now = SeedFixtures.NOW,
            timeZone = SeedFixtures.TIME_ZONE,
        )
        process.timeZone.value = ZoneId.of("America/New_York")

        // When
        val restarted = installation.restart()

        // Then
        assertNotSame(process, restarted)
        assertSame(restarted.dependencies, application.dependencies)
        assertSame(preferences, restarted.bindings.device.preferences)
        assertEquals(SeedFixtures.NOW, restarted.now)
        assertEquals("America/New_York", restarted.timeZone.value.id)
    }
}
