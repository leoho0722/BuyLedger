package com.leoho.buyledger.ui.app

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.lifecycle.Lifecycle
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.withFakePlatform
import com.leoho.buyledger.ui.navigation.AppCoordinator
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.navigation.AppTab
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試正式的 App 切換分頁、返回與開啟表單時的導覽 */
class AppNavigationFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("AppNavigationFlowTest")

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        installation.delete()
    }

    // spectra-scenario: android-app / Switching tabs
    /** 驗證走過每個分頁再回來時，開著的工具還在 */
    @Test
    fun selectTab_走過每個分頁再回來_保留開著的工具() {
        // Given
        val screen = launch()
        val coordinator = screen.coordinator
        openSettings(screen, coordinator)

        // When
        // 最後一個是更多分頁
        val visitedTabs = AppTab.entries.map { tab ->
            screen.selectTab(screen.string(tab.titleId))
            composeRule.waitForIdle()
            screen.onMain { coordinator.selectedTab }
        }

        // Then
        screen.waitForDescription(screen.string(R.string.action_back))
        assertEquals<List<AppTab>>(AppTab.entries, visitedTabs)
        val topKey = screen.onMain {
            coordinator.navigation.selectedBackStack.entries
                .last()
                .key
        }
        assertEquals<AppScreenKey>(AppScreenKey.Settings, topKey)
    }

    /** 驗證系統的返回操作先回到分頁的第一個畫面，再返回一次才離開 App */
    @Test
    fun goBack_分頁裡開著工具_先回到第一個畫面再離開App() {
        // Given
        val screen = launch()
        val coordinator = screen.coordinator
        openSettings(screen, coordinator)
        val lifecycle = screen.activity.lifecycle

        // When
        screen.goBack()
        waitForRoot(screen, coordinator)
        composeRule.waitForIdle()
        val isOpenAtRoot = screen.onMain { lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED) }
        screen.goBack()

        // Then
        assertTrue(isOpenAtRoot, "回到第一個畫面時已經離開 App")
        screen.waitUntil { !lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED) }
    }

    /** 驗證標題列的返回鍵回到分頁的第一個畫面 */
    @Test
    fun backButton_分頁裡開著工具_回到第一個畫面() {
        // Given
        val screen = launch()
        val coordinator = screen.coordinator
        openSettings(screen, coordinator)

        // When
        screen.clickDescription(screen.string(R.string.action_back))

        // Then
        waitForRoot(screen, coordinator)
        assertEquals(AppTab.MORE, screen.onMain { coordinator.selectedTab })
    }

    /** 驗證表單開著時沒有分頁列，關閉後才出現 */
    @Test
    fun presentForm_開啟與關閉表單_分頁列跟著消失與出現() {
        // Given
        val screen = launch()
        val coordinator = screen.coordinator
        val insights = screen.string(R.string.orders_filter_title_insights)

        // When
        screen.onMain {
            coordinator.select(AppTab.CAMPAIGNS)
            coordinator.campaigns.showForm(campaignId = null)
        }
        screen.waitUntilGone(insights)
        screen.onMain { coordinator.navigation.selectedBackStack.pop() }

        // Then
        screen.waitForText(insights)
        assertEquals(AppTab.CAMPAIGNS, screen.onMain { coordinator.selectedTab })
    }

    /**
     * 開啟 App 並等到顯示總覽與分頁列
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver {
        installation.start(overrides = { withFakePlatform() })
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.waitForText(R.string.dashboard_overview_title_overview)
        return screen
    }

    /**
     * 開啟更多分頁的設定，等到返回鍵出現
     *
     * @param screen 開著的畫面
     * @param coordinator 正式畫面使用的導覽
     */
    private fun openSettings(screen: ScreenDriver, coordinator: AppCoordinator) {
        screen.onMain { coordinator.navigate(Destination.Settings) }
        screen.waitForDescription(screen.string(R.string.action_back))
    }

    /**
     * 等到目前的分頁只剩第一個畫面，而且返回鍵已經消失
     *
     * @param screen 開著的畫面
     * @param coordinator 正式畫面使用的導覽
     */
    private fun waitForRoot(screen: ScreenDriver, coordinator: AppCoordinator) {
        val back = screen.string(R.string.action_back)
        screen.waitUntil { coordinator.navigation.selectedBackStack.entries.size == 1 }
        composeRule.waitUntil(TIMEOUT_MILLIS) { !screen.isDescribed(back) }
    }

    /** 測試共用的設定 */
    private companion object {

        /** 等待條件成立的上限 */
        const val TIMEOUT_MILLIS = 10_000L
    }
}
