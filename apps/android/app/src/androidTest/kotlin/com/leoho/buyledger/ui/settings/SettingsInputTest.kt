package com.leoho.buyledger.ui.settings

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.openSettings
import com.leoho.buyledger.testing.withFakePlatform
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試在設定頁輸入月目標時的還原、旋轉與鍵盤 */
class SettingsInputTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("SettingsInputTest")

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        installation.delete()
    }

    /** 驗證輸入後全部刪除時還原成原本的目標，返回再進設定頁仍相同 */
    @Test
    fun monthlyGoal_輸入後刪空_還原而且再進設定頁仍相同() {
        // Given
        val screen = launch()
        val initialGoal = screen.fieldText(screen.goalLabel)
        screen.type(screen.goalLabel, "1")

        // When
        screen.replaceText(screen.goalLabel, "")
        val emptiedGoal = screen.fieldText(screen.goalLabel)
        screen.pressImeAction(screen.goalLabel)
        val restoredGoal = screen.fieldText(screen.goalLabel)
        screen.clickDescription(screen.string(R.string.action_back))
        screen.openSettings()

        // Then
        assertEquals("80000", initialGoal)
        assertEquals("", emptiedGoal)
        assertEquals("80000", restoredGoal)
        assertEquals("80000", screen.fieldText(screen.goalLabel))
    }

    /** 驗證輸入期間旋轉時焦點與內容都保留，可以接著輸入 */
    @Test
    fun rotate_輸入月目標後_焦點與內容保留而且可以續打() {
        // Given
        val screen = launch()
        screen.type(screen.goalLabel, "9")

        // When
        screen.rotate()
        val isFocused = screen.isFocused(screen.goalLabel)
        screen.type(screen.goalLabel, "0")

        // Then
        assertTrue(isFocused, "旋轉後月目標失去焦點")
        assertEquals("90", screen.fieldText(screen.goalLabel))
    }

    // spectra-scenario: android-app / Rotating after hiding the keyboard
    /** 驗證收起鍵盤後旋轉時內容保留，鍵盤不會再彈出 */
    @Test
    fun rotate_收起鍵盤後_鍵盤保持收起而且內容保留() {
        // Given
        val screen = launch()
        screen.type(screen.goalLabel, "9")
        screen.pressImeAction(screen.goalLabel)

        // When
        screen.rotate()

        // Then
        assertEquals("9", screen.fieldText(screen.goalLabel))
        assertFalse(screen.isFocused(screen.goalLabel), "旋轉後月目標重新取得焦點")
        assertFalse(screen.isKeyboardShown(), "旋轉後鍵盤又彈出")
    }

    /**
     * 開啟 App 的設定，偏好是預設值
     *
     * @return 顯示著設定的畫面，測試結束時關閉
     */
    private fun launch(): ScreenDriver {
        installation.start(overrides = { withFakePlatform() })
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.openSettings()
        return screen
    }

    /** 月目標欄位朗讀的名稱 */
    private val ScreenDriver.goalLabel: String
        get() = string(R.string.dashboard_overview_label_goal_amount)
}
