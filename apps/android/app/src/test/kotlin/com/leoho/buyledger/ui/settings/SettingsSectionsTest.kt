package com.leoho.buyledger.ui.settings

import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.BiometryKind
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 App 鎖定的名稱與說明符合裝置支援的驗證方式 */
class SettingsSectionsTest {

    // spectra-scenario: app-lock / An Android device with a fingerprint reader
    // spectra-scenario: app-lock / Settings screen falls back to a neutral label
    /** 驗證指紋、臉部與沒有生物辨識時，名稱與說明各自指名使用的方式 */
    @Test
    fun appLockTexts_每一種驗證方式_指名使用的方式() {
        // When
        val titles = BiometryKind.entries.associateWith { it.unlockTitleId }
        val descriptions = BiometryKind.entries.associateWith { it.protectionDescriptionId }

        // Then
        assertEquals(
            mapOf(
                BiometryKind.FINGERPRINT to R.string.app_lock_unlock_fingerprint,
                BiometryKind.FACE to R.string.app_lock_unlock_face,
                BiometryKind.UNAVAILABLE to R.string.settings_preference_label_unlock,
            ),
            titles,
        )
        assertEquals(
            mapOf(
                BiometryKind.FINGERPRINT to R.string.settings_app_lock_footer_fingerprint,
                BiometryKind.FACE to R.string.settings_app_lock_footer_face,
                BiometryKind.UNAVAILABLE to R.string.settings_app_lock_footer_screen_lock,
            ),
            descriptions,
        )
    }
}
