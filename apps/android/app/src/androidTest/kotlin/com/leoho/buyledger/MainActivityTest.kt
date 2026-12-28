package com.leoho.buyledger

import android.app.Activity
import android.app.Application
import android.content.ComponentName
import android.content.Intent
import androidx.test.platform.app.InstrumentationRegistry
import kotlin.test.Test
import kotlin.test.assertTrue

/** 測試系統為了備份或還原建立行程時，使用者開啟 App 的處理 */
class MainActivityTest {

    // spectra-scenario: android-backup-and-transfer / Opening the app while the system is backing it up
    /** 驗證行程使用基底的 `Application` 時，Activity 建立後立刻結束，不會閃退 */
    @Test
    fun onCreate_行程使用基底的Application_結束自己() {
        // Given
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val context = instrumentation.targetContext
        val component = ComponentName(context, MainActivity::class.java)
        lateinit var activity: Activity

        // When
        instrumentation.runOnMainSync {
            activity = instrumentation.newActivity(
                MainActivity::class.java,
                context,
                null,
                Application(),
                Intent().setComponent(component),
                context.packageManager.getActivityInfo(component, 0),
                "",
                null,
                null,
                null,
            )
            instrumentation.callActivityOnCreate(activity, null)
        }

        // Then
        assertTrue(activity.isFinishing)
    }
}
