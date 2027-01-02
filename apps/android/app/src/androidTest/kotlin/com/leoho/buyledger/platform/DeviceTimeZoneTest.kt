package com.leoho.buyledger.platform

import android.Manifest
import android.app.AlarmManager
import androidx.test.platform.app.InstrumentationRegistry
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import java.time.ZoneId
import kotlin.test.AfterTest
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Duration.Companion.seconds

/** 測試裝置更改時區；會真的更改裝置的時區，結束時改回原本的 */
class DeviceTimeZoneTest {

    /** 測試的工具 */
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    /** 受測 App 的 context */
    private val context = instrumentation.targetContext.applicationContext

    /** 開始測試時裝置的時區 */
    private val originalZone = ZoneId.systemDefault()

    /** 取得更改時區的權限；一般的 App 沒有這個權限 */
    @BeforeTest
    fun setUp() {
        instrumentation.uiAutomation.adoptShellPermissionIdentity(Manifest.permission.SET_TIME_ZONE)
    }

    /** 改回原本的時區 */
    @AfterTest
    fun tearDown() {
        changeSystemTimeZone(originalZone)
        instrumentation.uiAutomation.dropShellPermissionIdentity()
    }

    /** 驗證行程執行中系統更改時區時，不重新建立就讀到新的時區 */
    @Test
    fun zone_執行中系統更改時區_改用新的時區() {
        // Given
        val deviceTimeZone = DeviceTimeZone(context)
        val initialZone = deviceTimeZone.zone.value
        val newZone = listOf("Asia/Tokyo", "America/New_York").map(ZoneId::of).first { it != originalZone }

        // When
        changeSystemTimeZone(newZone)
        val changedZone = runBlocking { withTimeout(10.seconds) { deviceTimeZone.zone.first { it != initialZone } } }

        // Then
        assertEquals(originalZone, initialZone)
        assertEquals(newZone, changedZone)
    }

    /**
     * 更改裝置的時區
     *
     * @param zone 新的時區
     */
    private fun changeSystemTimeZone(zone: ZoneId) {
        context.getSystemService(AlarmManager::class.java).setTimeZone(zone.id)
    }
}
