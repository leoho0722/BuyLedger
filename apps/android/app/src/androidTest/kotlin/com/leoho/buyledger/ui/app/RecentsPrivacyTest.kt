package com.leoho.buyledger.ui.app

import android.app.Activity
import android.os.Build
import android.view.WindowManager
import androidx.activity.compose.LocalActivity
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.lifecycle.createSavedStateHandle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.testing.FakePreferences
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestContentHost
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.withFakePlatform
import com.leoho.buyledger.ui.navigation.AppCoordinatorViewModel
import com.leoho.buyledger.ui.navigation.makeRootStoreFactories
import io.github.leoho0722.leokit.LKTheme
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import org.junit.Rule

/**
 * 測試啟用 App 鎖定時，App 要求系統不在最近使用的 App 顯示畫面
 *
 * 只確認 App 提出的要求；最近使用的畫面由各裝置的桌面顯示，沒有可以讀取的介面
 */
class RecentsPrivacyTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("RecentsPrivacyTest")

    /** 顯示 App 根畫面的 Activity */
    private var openedHost: TestContentHost? = null

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        openedHost?.close()
        installation.delete()
    }

    // spectra-scenario: android-app / Opening the recent apps view
    /** 驗證啟用 App 鎖定時要求系統不顯示畫面 */
    @Test
    fun launch_啟用App鎖定_要求不顯示在最近使用的App() {
        // When
        val isHidden = isHiddenAfterLaunch(isLockEnabled = true)

        // Then
        assertTrue(isHidden, "最近使用的 App 看得到畫面")
    }

    /** 驗證沒有啟用 App 鎖定時，系統可以照常顯示畫面 */
    @Test
    fun launch_沒有啟用App鎖定_可以顯示在最近使用的App() {
        // When
        val isHidden = isHiddenAfterLaunch(isLockEnabled = false)

        // Then
        assertFalse(isHidden, "沒有啟用 App 鎖定卻隱藏畫面")
    }

    /**
     * 顯示 App 的根畫面，等到總覽出現後讀取它對系統的要求
     *
     * Android 13 以上的設定只能寫入，所以把根畫面看到的 Activity 換成記錄要求的替身；
     * 之前的版本直接讀取視窗的設定
     *
     * @param isLockEnabled 是否啟用 App 鎖定，啟用時驗證會立刻通過
     * @return 是否要求系統不顯示畫面
     */
    private fun isHiddenAfterLaunch(isLockEnabled: Boolean): Boolean {
        val preferences = FakePreferences(mapOf(PreferencesCodec.BIOMETRIC_UNLOCK_KEY to isLockEnabled))
        val process = installation.start(overrides = { withFakePlatform(preferences = preferences) })
        val isSettingWriteOnly = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
        val recorder = composeRule.runOnUiThread { RecentsScreenshotRecorder() }
        val host = TestContentHost {
            val dependencies = process.dependencies
            val coordinator = viewModel {
                AppCoordinatorViewModel(
                    session = dependencies.session,
                    rootStores = makeRootStoreFactories(dependencies.environment),
                    savedStateHandle = createSavedStateHandle(),
                )
            }.coordinator
            val activity = if (isSettingWriteOnly) recorder else LocalActivity.current
            CompositionLocalProvider(LocalActivity provides activity) {
                LKTheme { BuyLedgerApp(dependencies, coordinator) }
            }
        }.also { openedHost = it }
        val screen = host.launch(composeRule).also { openedScreen = it }
        screen.waitForText(R.string.dashboard_overview_title_overview)
        if (isSettingWriteOnly) return screen.onMain { recorder.isScreenshotEnabled } == false
        val window = screen.activity.window
        return screen.onMain { window.attributes.flags and WindowManager.LayoutParams.FLAG_SECURE != 0 }
    }

    /** 記錄最近使用的 App 能不能顯示畫面，不會真的顯示 */
    private class RecentsScreenshotRecorder : Activity() {

        /** 最後一次的設定；沒有設定過時為 `null`，系統預設可以顯示 */
        var isScreenshotEnabled: Boolean? = null
            private set

        /**
         * 記錄設定
         *
         * @param enabled 系統能不能把畫面用在最近使用的 App
         */
        override fun setRecentsScreenshotEnabled(enabled: Boolean) {
            isScreenshotEnabled = enabled
        }
    }
}
