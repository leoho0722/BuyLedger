package com.leoho.buyledger.ui.app

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.lifecycle.ProcessLifecycleOwner
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.R
import com.leoho.buyledger.session.ScenePhaseReporter
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.presentation.session.LaunchPhase
import com.leoho.buyledger.shared.presentation.session.SessionScenePhase
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.withFakePlatform
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertSame
import kotlin.test.assertTrue

/** 測試正式的 App 從啟動到顯示總覽 */
class AppLaunchTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("AppLaunchTest")

    /** 目前的畫面 */
    private var screen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        screen?.close()
        installation.delete()
    }

    // spectra-scenario: android-app / First launch on a new device
    /** 驗證第一次啟動時建立空的帳本，沒有舊版資料，並顯示總覽 */
    @Test
    fun launch_新安裝_建立空的帳本並顯示總覽() {
        // Given
        val process = installation.start(overrides = { withFakePlatform() })

        // When
        val screen = launch()

        // Then
        screen.waitForText(R.string.dashboard_overview_title_overview)
        assertTrue(installation.paths.databaseFile.exists(), "沒有建立資料庫檔案")
        assertEquals(LegacyDataState.ABSENT, process.dependencies.session.state.value.legacyData)
    }

    // spectra-scenario: android-app / Rotating during the launch
    /** 驗證啟動準備期間旋轉時沿用同一個 Store，準備不重做，也沒有回報進入背景 */
    @Test
    fun rotate_啟動準備期間_沿用同一個Store而且不重做() {
        // Given
        val process = installation.start(overrides = { withFakePlatform() }, holdsIO = true)
        val screen = launch()
        val session = process.dependencies.session
        val phases = mutableListOf<SessionScenePhase>()
        screen.onMain { ProcessLifecycleOwner.get().lifecycle.addObserver(ScenePhaseReporter(phases::add)) }
        InstrumentationRegistry.getInstrumentation().waitForIdleSync()
        val heldCount = process.ioGate.heldCount

        // When
        screen.rotate()

        // Then
        assertSame(session, process.dependencies.session)
        assertEquals(LaunchPhase.Preparing(isUpdatingData = false), session.state.value.phase)
        // 準備的第一步是讀取檔案，重做時會多一個等待中的工作
        assertEquals(heldCount, process.ioGate.heldCount)
        assertEquals(listOf(SessionScenePhase.ACTIVE), screen.onMain { phases.toList() })
        process.ioGate.release()
        screen.waitForText(R.string.dashboard_overview_title_overview)
    }

    /**
     * 開啟 App
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver = composeRule.launchMainActivity().also { screen = it }
}
