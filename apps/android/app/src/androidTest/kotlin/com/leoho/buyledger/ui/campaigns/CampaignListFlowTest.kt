package com.leoho.buyledger.ui.campaigns

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.debugsupport.LedgerQueryTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.MockCalendarReminders
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedQueryFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.openCampaigns
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.navigation.AppTab
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.days

/** 測試開團清單的內容、篩選、刪除與讀取失敗 */
class CampaignListFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "CampaignListFlowTest")

    /** 開團的讀取回覆之前等待的關卡 */
    private val gate = TestGate()

    /** 放行還在等待的讀取，行程才能結束 */
    @AfterTest
    fun tearDown() {
        gate.release()
    }

    // spectra-scenario: progress-indicator / Campaign row reads each progress title followed by its value
    // spectra-scenario: assistive-element-grouping / Campaign row is one traversal stop
    /** 驗證正體中文時，一列朗讀成一個元素，進度的名稱之後接著數值 */
    @Test
    fun semantics_正體中文_進度標題後接目前值() {
        // Given
        val screen = launch()
        screen.setAppLanguage("zh-Hant-TW")

        // When
        val texts = readKoreaRow(screen)

        // Then
        assertEquals(listOf("到貨", "0/3", "收款", "$11,800"), texts.takeLast(4))
        assertTrue(texts.containsAll(listOf(SeedFixtures.Campaigns.KOREA_NAME, "開團中")), "整列的文字：$texts")
    }

    // spectra-scenario: progress-indicator / Progress titles follow the app language
    /** 驗證 App 使用英文時，進度的名稱是英文，之後同樣接著數值 */
    @Test
    fun semantics_英文_進度標題後接目前值() {
        // Given
        val screen = launch()
        screen.setAppLanguage("en")

        // When
        val texts = readKoreaRow(screen)

        // Then
        val received = formatTwd("11800", screen.locale)
        assertEquals(listOf("Arrived", "0/3", "Payment", received), texts.takeLast(4))
    }

    // spectra-scenario: campaign-management / Open the campaign tab
    // spectra-scenario: campaign-management / No campaigns shows an empty state
    /** 驗證沒有開團時說明怎麼新增，而且可以新增 */
    @Test
    fun launch_沒有開團_顯示空狀態() {
        // Given
        val screen = launch(SeedProfile.EMPTY)

        // When
        screen.openCampaigns()

        // Then
        screen.waitForText(R.string.orders_edit_label_no_campaigns)
        assertTrue(screen.isShown(screen.string(R.string.campaigns_list_message_tap_topright)))
        assertTrue(screen.isDescribed(screen.string(R.string.campaigns_list_label_add_campaign)))
    }

    // spectra-scenario: honest-state-feedback / Repeated failure does not loop
    /** 驗證重試時重新讀取，再次失敗後停在失敗畫面，不會自動再讀取，仍然可以重試；之後往返其他分頁也一樣 */
    @Test
    fun retry_每次讀取都失敗_仍顯示失敗畫面與重試鍵() {
        // Given
        val screen = launchWithFailedCampaigns()
        val failure = screen.string(R.string.campaigns_list_message_campaigns_load_failed)

        // When
        gate.hold()
        screen.click(screen.string(R.string.common_action_button_retry))
        screen.waitUntilGone(failure)
        gate.release()
        screen.waitForText(failure)
        // 之後再有讀取時會停在關卡，畫面不會再回到失敗
        gate.hold()

        // Then
        assertStaysFailed(screen)
        assertEquals(0, gate.waitingCount, "失敗之後又自動讀取")
        leaveAndReturn(screen, AppTab.DASHBOARD)
        assertStaysFailed(screen)
    }

    /** 驗證讀取失敗時往返總覽與訂單分頁，回來之後的讀取也失敗，之後停在失敗畫面，沒有回到讀取中 */
    @Test
    fun selectTab_讀取失敗後往返分頁_仍顯示失敗畫面與重試鍵() {
        // Given
        val screen = launchWithFailedCampaigns()

        listOf(AppTab.DASHBOARD, AppTab.ORDERS).forEach { tab ->
            // When
            leaveAndReturn(screen, tab)

            // Then
            assertStaysFailed(screen)
        }
    }

    /** 驗證長按選單的刪除要先確認，取消時不刪除 */
    @Test
    fun confirmDelete_長按選單先取消再確認_確認後才移除() {
        // Given
        val screen = launch()
        screen.openCampaigns()
        val question = askKoreaDeletion(screen)

        // When
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(question)
        val isKeptAfterCancel = screen.isShown(SeedFixtures.Campaigns.KOREA_NAME)
        askKoreaDeletion(screen)
        screen.click(screen.string(R.string.common_action_button_delete))

        // Then
        assertTrue(isKeptAfterCancel, "取消之後開團就不見了")
        screen.waitUntilGone(SeedFixtures.Campaigns.KOREA_NAME)
        screen.waitForText(SeedFixtures.Campaigns.JAPAN_NAME)
    }

    // spectra-scenario: campaign-write-ordering / Calendar failure does not resurrect the campaign
    // spectra-scenario: android-app / Deleting a campaign without calendar permission
    // spectra-scenario: campaign-calendar-reminder / Reminder removal without calendar access tells the user
    /** 驗證沒有行事曆權限時不詢問權限，開團仍然刪除，而且只告知一次提醒沒有移除 */
    @Test
    fun confirmDelete_沒有行事曆權限_開團已刪除而且只告知一次() {
        // Given
        val calendar = MockCalendarReminders()
        val screen = launch(calendar = calendar)
        screen.addKoreaReminder()
        calendar.revokeAccess()
        val requestCount = calendar.requestCount
        screen.clickDescription(screen.string(R.string.action_back))
        screen.waitUntilGone(screen.string(R.string.orders_general_label_campaign_details))
        val notice = screen.string(R.string.campaigns_general_message_deleted_campaign_reminder_removal_failed)

        // When
        askKoreaDeletion(screen)
        screen.click(screen.string(R.string.common_action_button_delete))

        // Then
        screen.waitForText(notice)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(notice)
        assertTrue(screen.staysHidden(notice), "同一則通知顯示了兩次")
        assertFalse(screen.isShown(SeedFixtures.Campaigns.KOREA_NAME), "開團沒有刪除")
        assertEquals(requestCount, calendar.requestCount, "刪除開團時詢問了權限")
    }

    // spectra-scenario: android-app / Turning off a reminder without calendar permission
    // spectra-scenario: campaign-calendar-reminder / Reminder removal without calendar access tells the user
    /** 驗證沒有行事曆權限時不詢問權限，提醒仍然關閉，而且只告知一次事件沒有移除 */
    @Test
    fun turnOffReminder_沒有行事曆權限_提醒已關閉而且只告知一次() {
        // Given
        val calendar = MockCalendarReminders()
        val screen = launch(calendar = calendar)
        screen.addKoreaReminder()
        calendar.revokeAccess()
        val requestCount = calendar.requestCount
        val notice = screen.string(R.string.campaigns_general_message_reminder_event_removal_failed)
        val reminder = screen.string(R.string.campaigns_detail_label_order_reminder)

        // When
        screen.editShownCampaign()
        screen.scrollAndClick(reminder)
        screen.saveEditedCampaign()

        // Then
        screen.waitForText(notice)
        screen.click(screen.string(R.string.orders_merge_label_ok))
        screen.waitUntilGone(notice)
        assertTrue(screen.staysHidden(notice), "同一則通知顯示了兩次")
        assertFalse(screen.isShown(reminder), "詳情仍然顯示提醒")
        assertEquals(requestCount, calendar.requestCount, "關閉提醒時詢問了權限")
    }

    /** 驗證看過詳情後返回，旋轉之後停在清單 */
    @Test
    fun goBack_看過詳情後返回並旋轉_停在開團列表() {
        // Given
        val screen = launch()
        screen.openKoreaCampaign()

        // When
        screen.goBack()
        screen.waitUntilGone(screen.string(R.string.orders_general_label_campaign_details))
        screen.rotate()

        // Then
        screen.scrollListToTag(koreaTag)
        assertFalse(screen.isShown(screen.string(R.string.orders_general_label_campaign_details)))
    }

    // spectra-scenario: campaign-management / Filter to ongoing campaigns
    /** 驗證只看開團中時，已收單的開團不顯示 */
    @Test
    fun selectStatus_開團中_隱藏已收單的開團() {
        // Given
        val screen = launch()
        screen.openCampaigns()
        screen.scrollListToTag(koreaTag)

        // When
        chooseFilter(screen, screen.string(R.string.common_general_label_active))

        // Then
        screen.waitUntilGone(SeedFixtures.Campaigns.JAPAN_NAME)
        assertTrue(screen.isShown(SeedFixtures.Campaigns.KOREA_NAME))
    }

    // spectra-scenario: campaign-management / Switch grouping to month
    /** 驗證按月分組時，區段的標題是年與月 */
    @Test
    fun selectGrouping_按月分組_標題是年與月() {
        // Given
        val screen = launch()
        screen.openCampaigns()
        screen.scrollListToTag(koreaTag)

        // When
        chooseFilter(screen, screen.string(R.string.campaigns_general_label_group_month))

        // Then
        screen.waitForText(koreaOpenDate(screen, DateStyle.YEAR_MONTH_TITLE))
    }

    // spectra-scenario: campaign-management / Year grouping keeps the open date visible
    /** 驗證按年分組時，標題是年與月，每一列另外顯示開團日期 */
    @Test
    fun selectGrouping_按年分組_每一列顯示開團日期() {
        // Given
        val screen = launch()
        screen.openCampaigns()
        screen.scrollListToTag(koreaTag)

        // When
        chooseFilter(screen, screen.string(R.string.campaigns_general_label_group_year))

        // Then
        val openDate = koreaOpenDate(screen, DateStyle.SHORT_DATE_WEEKDAY)
        screen.waitForText(openDate)
        assertTrue(screen.isShown(koreaOpenDate(screen, DateStyle.YEAR_TITLE)))
        assertTrue(screen.isShown(koreaOpenDate(screen, DateStyle.MONTH_TITLE)))
        assertEquals(openDate, composeRule.campaignRowTexts(SeedFixtures.Campaigns.KOREA_ID).first())
    }

    /**
     * 開啟 App
     *
     * @param profile 種子的組合
     * @param calendar 行事曆提醒
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @return 停在總覽的畫面
     */
    private fun launch(
        profile: SeedProfile = SeedProfile.CAMPAIGNS_WITH_ORDERS,
        calendar: CalendarReminderScheduler = MockCalendarReminders(),
        faults: LedgerFaults = LedgerFaults(),
    ): ScreenDriver = app.launch(profile, calendar = calendar, faults = faults)

    /**
     * 開啟 App 與開團清單，開團的每次讀取都失敗；返回時 [gate] 是開著的
     *
     * @return 顯示著失敗訊息的畫面
     */
    private fun launchWithFailedCampaigns(): ScreenDriver {
        // 進入清單時遇到失敗會自動重新讀取，所以先停在讀取中，之後的失敗才不會立刻被取代
        gate.hold()
        val fault = ScriptedQueryFault(LedgerQueryTarget.CAMPAIGNS, gate = gate)
        val launched = launch(faults = LedgerFaults(query = fault))
        launched.openCampaigns()
        launched.waitForDescription(launched.string(R.string.common_action_label_loading))
        gate.release()
        launched.waitForText(R.string.campaigns_list_message_campaigns_load_failed)
        return launched
    }

    /**
     * 切換到另一個分頁再回到開團，等到這次的讀取也失敗；之後的讀取都停在關卡，畫面不會再回到失敗
     *
     * @param screen 顯示著失敗訊息的畫面
     * @param tab 中途停留的分頁
     */
    private fun leaveAndReturn(screen: ScreenDriver, tab: AppTab) {
        val failure = screen.string(R.string.campaigns_list_message_campaigns_load_failed)
        gate.hold()
        screen.openTab(tab)
        screen.waitUntilGone(failure)
        screen.openTab(AppTab.CAMPAIGNS)
        // 回到清單會重新讀取，先停在讀取中，才分得出之後看到的是這次讀取的失敗
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        gate.release()
        screen.waitForText(failure)
        gate.hold()
    }

    /**
     * 經過一段時間之後，確認仍是失敗畫面與重試鍵，沒有回到讀取中，也沒有當成空的清單
     *
     * @param screen 顯示著失敗訊息的畫面，之後的讀取都停在關卡
     */
    private fun assertStaysFailed(screen: ScreenDriver) {
        assertTrue(screen.staysHidden(screen.string(R.string.orders_edit_label_no_campaigns)), "失敗顯示成空的清單")
        assertTrue(screen.isShown(screen.string(R.string.campaigns_list_message_campaigns_load_failed)))
        assertTrue(screen.isShown(screen.string(R.string.common_action_button_retry)))
        assertFalse(screen.isDescribed(screen.string(R.string.common_action_label_loading)), "失敗之後又回到讀取中")
    }

    /**
     * 開啟開團清單，讀取四月韓國團那一列
     *
     * @param screen 停在總覽的畫面
     * @return 朗讀的全部文字
     */
    private fun readKoreaRow(screen: ScreenDriver): List<String> {
        screen.openCampaigns()
        screen.scrollListToTag(koreaTag)
        return composeRule.campaignRowTexts(SeedFixtures.Campaigns.KOREA_ID)
    }

    /**
     * 長按四月韓國團並選擇刪除，等到確認框出現
     *
     * @param screen 顯示著開團清單的畫面
     * @return 確認框的內文
     */
    private fun askKoreaDeletion(screen: ScreenDriver): String {
        val name = SeedFixtures.Campaigns.KOREA_NAME
        screen.scrollListToTag(koreaTag)
        screen.longClick(name)
        composeRule.clickMenuItem(screen.string(R.string.common_action_button_delete))
        return screen.string(R.string.campaigns_detail_message_delete_cannot_be_undone, name).also(screen::waitForText)
    }

    /**
     * 選擇篩選與分組選單的一項
     *
     * @param screen 顯示著開團清單的畫面
     * @param option 選項的文字
     */
    private fun chooseFilter(screen: ScreenDriver, option: String) {
        screen.clickDescription(screen.string(R.string.orders_list_label_filter_group))
        composeRule.clickMenuItem(option)
    }

    /**
     * 四月韓國團的開團日期
     *
     * @param screen 決定語言的畫面
     * @param style 顯示樣式
     * @return 顯示的文字
     */
    private fun koreaOpenDate(screen: ScreenDriver, style: DateStyle): String {
        val openDate = SeedFixtures.NOW - 20.days
        return formatDate(openDate.toEpochMilliseconds(), style, SeedFixtures.TIME_ZONE, screen.locale)
    }

    /** 測試共用的資料 */
    private companion object {

        /** 四月韓國團那一列的標記 */
        val koreaTag = BLTestTags.campaign(SeedFixtures.Campaigns.KOREA_ID)
    }
}
