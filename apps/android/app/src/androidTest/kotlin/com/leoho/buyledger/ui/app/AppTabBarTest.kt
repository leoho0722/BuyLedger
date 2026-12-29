package com.leoho.buyledger.ui.app

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.toPixelMap
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.isSelected
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestContentHost
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.withFakePlatform
import com.leoho.buyledger.testing.withTelemetryDeclined
import com.leoho.buyledger.ui.navigation.AppTab
import io.github.leoho0722.leokit.LKTheme
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試畫面底部的分頁列，以及切換 App 語言後的分頁與標題 */
class AppTabBarTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 目前的分頁 */
    private var selectedTab by mutableStateOf(AppTab.DASHBOARD)

    /** 進行中的訂單筆數 */
    private var activeOrderCount by mutableIntStateOf(0)

    /** 只有分頁列的畫面 */
    private val host = TestContentHost {
        LKTheme { AppTabBar(selectedTab, activeOrderCount, onSelect = { selectedTab = it }) }
    }

    /** 和裝置上的 App 隔離的安裝，開啟正式 App 的測試使用 */
    private val installation = TestInstallation("AppTabBarTest")

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        host.close()
        installation.delete()
    }

    /** 驗證五個分頁由左而右依序是總覽、訂單、開團、分析與更多，一開始在總覽 */
    @Test
    fun appTabBar_開啟_依序顯示五個分頁() {
        // When
        val screen = launch()
        val titles = composeRule
            .onAllNodes(isSelectable())
            .fetchSemanticsNodes()
            .sortedBy { it.positionInRoot.x }
            .map { it.config[SemanticsProperties.Text].single().text }

        // Then
        val expected = listOf(
            R.string.dashboard_overview_title_overview,
            R.string.orders_list_title,
            R.string.orders_detail_title_campaigns,
            R.string.orders_filter_title_insights,
            R.string.common_action_label_more,
        ).map { screen.string(it) }
        assertEquals(expected, titles)
        composeRule.onNode(isSelected()).assert(hasText(expected.first()))
    }

    /** 驗證點擊分頁時選到它，其他分頁不再是選取的狀態 */
    @Test
    fun onSelect_點擊每個分頁_只選取點擊的分頁() {
        // Given
        val screen = launch()

        AppTab.entries.reversed().forEach { tab ->
            // When
            screen.selectTab(screen.string(tab.titleId))

            // Then
            assertEquals(tab, screen.onMain { selectedTab })
            composeRule.onNode(isSelected()).assert(hasText(screen.string(tab.titleId)))
        }
    }

    /** 驗證有進行中的訂單時，訂單分頁顯示徽章，其他分頁沒有；降為零之後消失 */
    @Test
    fun activeOrderCount_由零增加再歸零_徽章跟著出現與消失() {
        // Given
        val screen = launch()
        val hasBadgeAtZero = composeRule.hasTabBadge(screen, AppTab.ORDERS)

        // When
        screen.onMain { activeOrderCount = 12 }
        val tabsWithBadge = AppTab.entries.filter { composeRule.hasTabBadge(screen, it) }
        screen.onMain { activeOrderCount = 0 }

        // Then
        assertFalse(hasBadgeAtZero, "沒有訂單時顯示了徽章")
        assertEquals(listOf(AppTab.ORDERS), tabsWithBadge)
        assertFalse(composeRule.hasTabBadge(screen, AppTab.ORDERS), "歸零之後徽章還在")
    }

    /** 驗證筆數改變時徽章的數字跟著改變，回到原來的筆數時和原來相同 */
    @Test
    fun activeOrderCount_筆數改變_徽章的數字跟著改變() {
        // Given
        val screen = launch()
        val four = captureOrdersTab(screen, count = 4)

        // When
        val five = captureOrdersTab(screen, count = 5)
        val fourAgain = captureOrdersTab(screen, count = 4)

        // Then
        assertFalse(four.contentEquals(five), "徽章沒有顯示新的筆數")
        assertContentEquals(four, fourAgain)
    }

    // spectra-scenario: app-localization / Root titles update in both directions
    /** 驗證 App 語言由正體中文換成英文、再換回正體中文時，分頁列與每個分頁的標題都跟著改變 */
    @Test
    fun setAppLanguage_英文與正體中文互換_分頁與標題跟著改變() {
        // Given
        // App 語言由正式的偏好設定讀寫，替身不會收到系統的改變
        installation.start(
            overrides = { withFakePlatform(preferences = device.preferences.withTelemetryDeclined()) },
        )
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.setAppLanguage("zh-Hant-TW")

        // When
        screen.setAppLanguage("en")
        screen.waitForText(ENGLISH_TITLES.first())
        val englishTabs = tabLabels()
        val englishTitles = rootTitles(screen, englishTabs)
        screen.setAppLanguage("zh-Hant-TW")
        screen.waitForText(CHINESE_TITLES.first())
        val chineseTabs = tabLabels()
        val chineseTitles = rootTitles(screen, chineseTabs)

        // Then
        assertEquals(ENGLISH_TITLES, englishTabs)
        assertEquals(ENGLISH_TITLES, englishTitles)
        assertEquals(CHINESE_TITLES, chineseTabs)
        assertEquals(CHINESE_TITLES, chineseTitles)
    }

    /**
     * 分頁列由左而右的名稱
     *
     * @return 每個分頁顯示的文字
     */
    private fun tabLabels(): List<String> = composeRule
        .onAllNodes(SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Tab))
        .fetchSemanticsNodes()
        .sortedBy { it.positionInRoot.x }
        .map { it.config[SemanticsProperties.Text].single().text }

    /**
     * 依序切換分頁，讀取每個分頁最上面的標題；只找兩種語言的分頁名稱，沒有跟著換的標題也看得出來
     *
     * @param screen 開著正式 App 的畫面
     * @param tabs 要切換的分頁名稱
     * @return 每個分頁的標題
     */
    private fun rootTitles(screen: ScreenDriver, tabs: List<String>): List<String> = tabs.map { tab ->
        screen.selectTab(tab)
        val isTitle = SemanticsMatcher("是分頁的名稱") { node ->
            node.config
                .getOrNull(SemanticsProperties.Text)
                .orEmpty()
                .any { it.text in ENGLISH_TITLES || it.text in CHINESE_TITLES }
        }
        composeRule
            .onAllNodes(isTitle and !isSelectable())
            .fetchSemanticsNodes()
            .minBy { it.positionInRoot.y }
            .config[SemanticsProperties.Text]
            .first()
            .text
    }

    /**
     * 開啟只有分頁列的畫面
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver = host.launch(composeRule).also { openedScreen = it }

    /**
     * 更改筆數，擷取訂單分頁顯示的樣子
     *
     * @param screen 開著的畫面
     * @param count 進行中的訂單筆數
     * @return 由左而右、由上而下的像素
     */
    private fun captureOrdersTab(screen: ScreenDriver, count: Int): IntArray {
        screen.onMain { activeOrderCount = count }
        return composeRule.captureTab(screen, AppTab.ORDERS).toPixelMap().buffer
    }

    /** 兩種語言的分頁名稱 */
    private companion object {

        /** 英文的分頁名稱，由左而右 */
        val ENGLISH_TITLES = listOf("Overview", "Orders", "Campaigns", "Insights", "More")

        /** 正體中文的分頁名稱，由左而右 */
        val CHINESE_TITLES = listOf("總覽", "訂單", "開團", "分析", "更多")
    }
}
