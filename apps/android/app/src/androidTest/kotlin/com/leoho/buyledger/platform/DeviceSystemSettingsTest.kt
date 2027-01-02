package com.leoho.buyledger.platform

import android.content.ContextWrapper
import android.content.Intent
import android.provider.Settings
import androidx.test.platform.app.InstrumentationRegistry
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

/** 驗證開啟系統設定時送出的 Intent；攔下 Intent，不離開測試畫面 */
class DeviceSystemSettingsTest {

    // spectra-scenario: system-setting-deference / Calendar permission prompt offers a shortcut
    /** 驗證送出的 Intent 指向本 App 在系統設定裡的頁面，而且裝置上有 Activity 能處理 */
    @Test
    fun open_開啟系統設定_送出本App的設定頁而且系統能處理() {
        // Given
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val started = mutableListOf<Intent>()
        val recordingContext = object : ContextWrapper(context) {
            /**
             * 記下要開啟的畫面，不真的開啟
             *
             * @param intent 要開啟的畫面
             */
            override fun startActivity(intent: Intent) {
                started += intent
            }
        }

        // When
        DeviceSystemSettings(recordingContext).open()

        // Then
        val intent = started.single()
        assertEquals(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, intent.action)
        assertEquals("package:${context.packageName}", intent.dataString)
        assertTrue(intent.flags and Intent.FLAG_ACTIVITY_NEW_TASK != 0, "不是在新的工作開啟")
        assertNotNull(intent.resolveActivity(context.packageManager), "裝置上沒有能處理的 Activity")
    }
}
