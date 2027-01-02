package com.leoho.buyledger.ui.campaigns

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.calendar.TestCalendar
import com.leoho.buyledger.platform.calendar.TestCalendarEvent
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import kotlinx.coroutines.flow.MutableStateFlow
import org.junit.Rule
import java.time.LocalDate
import java.time.ZoneOffset
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試開團的提醒寫進裝置的行事曆，以及識別碼指向別的事件時不動它 */
class CampaignCalendarFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "CampaignCalendarFlowTest")

    /** 裝置上測試自己的行事曆 */
    private val calendar = TestCalendar()

    /** 刪除測試建立的行事曆，畫面與檔案由 [app] 處理 */
    @AfterTest
    fun tearDown() {
        calendar.close()
    }

    // spectra-scenario: android-app / Changing the date on the same device
    /** 驗證更改提醒日期之後，行事曆只有一個事件，而且在新的日期 */
    @Test
    fun changeDate_事件由這台裝置建立_只剩新日期的事件() {
        // Given
        val screen = launchWithReminder()
        val previous = calendar.events().single()

        // When
        changeReminderDate(screen)

        // Then
        screen.waitForText(R.string.campaigns_reminder_message_updated)
        screen.waitUntil { calendar.events().singleOrNull()?.let { it.id != previous.id } == true }
        assertEquals(newDateUtcMillis, calendar.events().single().startUtcMillis)
        assertNoFailureNotice(screen)
    }

    // spectra-scenario: campaign-calendar-reminder / Each completed reminder change is confirmed
    /** 驗證關閉提醒之後，詳情短暫說明已經移除，而且行事曆沒有事件 */
    @Test
    fun turnOffReminder_事件由這台裝置建立_說明已經移除() {
        // Given
        val screen = launchWithReminder()

        // When
        screen.editShownCampaign()
        screen.scrollAndClick(screen.string(R.string.campaigns_detail_label_order_reminder))
        screen.saveEditedCampaign()

        // Then
        screen.waitForText(R.string.campaigns_reminder_message_removed)
        assertEquals(emptyList(), calendar.events())
        // 短暫顯示之後自己消失，不必按掉
        screen.waitUntilGone(screen.string(R.string.campaigns_reminder_message_removed))
    }

    // spectra-scenario: android-app / Changing the date after a restore
    /** 驗證識別碼指向使用者自己的事件時，更改日期會建立新的事件，那個事件不變 */
    @Test
    fun changeDate_識別碼指向別的事件_新增事件而且原本的不變() {
        // Given
        val screen = launchWithReminder()
        val foreign = replaceReminderWithForeignEvent()

        // When
        changeReminderDate(screen)

        // Then
        screen.waitUntil { calendar.events().size == 2 }
        assertNoFailureNotice(screen)
        // 建立新的事件之後才移除舊的，所以等處理完再讀
        val events = calendar.events()
        assertEquals(2, events.size)
        assertEquals(foreign, events.first())
        assertEquals(newDateUtcMillis, events.last().startUtcMillis)
    }

    // spectra-scenario: android-app / A stored identifier that refers to another event
    /** 驗證識別碼指向使用者自己的事件時，刪除開團不會刪除那個事件 */
    @Test
    fun deleteCampaign_識別碼指向別的事件_開團已刪除而且事件不變() {
        // Given
        val screen = launchWithReminder()
        val foreign = replaceReminderWithForeignEvent()

        // When
        screen.chooseCampaignAction(screen.string(R.string.orders_general_label_delete_campaign))
        screen.click(screen.string(R.string.common_action_button_delete))

        // Then
        screen.waitUntilGone(screen.string(R.string.orders_general_label_campaign_details))
        screen.waitForText(SeedFixtures.Campaigns.JAPAN_NAME)
        assertFalse(screen.isShown(SeedFixtures.Campaigns.KOREA_NAME), "開團沒有刪除")
        assertNoFailureNotice(screen)
        assertEquals(listOf(foreign), calendar.events())
    }

    /**
     * 開啟 App 並替四月韓國團建立提醒
     *
     * @return 顯示著它的詳情的畫面，行事曆已經有一個事件
     */
    private fun launchWithReminder(): ScreenDriver {
        val launched = app.launch(
            SeedProfile.CAMPAIGNS_WITH_ORDERS,
            calendar = calendar.makeScheduler(MutableStateFlow(SeedFixtures.TIME_ZONE)),
        )
        launched.addKoreaReminder()
        return launched
    }

    /**
     * 把提醒的事件換成使用者自己的事件
     *
     * @return 換掉之後的事件
     */
    private fun replaceReminderWithForeignEvent(): TestCalendarEvent {
        calendar.replaceWithForeignEvent(calendar.events().single().id)
        return calendar.events().single()
    }

    /**
     * 在編輯表單把提醒改到 [newDate] 並儲存
     *
     * @param screen 顯示著四月韓國團詳情的畫面
     */
    private fun changeReminderDate(screen: ScreenDriver) {
        screen.editShownCampaign()
        screen.scrollAndClick(screen.string(R.string.campaigns_edit_reminder_date))
        composeRule.pickDate(screen, newDate)
        screen.saveEditedCampaign()
    }

    /**
     * 確認接下來也沒有告知舊的提醒沒有移除
     *
     * @param screen 剛儲存或刪除開團的畫面
     */
    private fun assertNoFailureNotice(screen: ScreenDriver) {
        val isHidden = screen.staysHidden(screen.string(R.string.orders_list_label_operation_failed))
        assertTrue(isHidden, "告知了沒有發生的失敗")
    }

    /** 測試共用的日期 */
    private companion object {

        /** 更改之後的提醒日期，和預設的提醒 (5 月 7 日) 同一個月 */
        val newDate: LocalDate = LocalDate.of(2026, 5, 20)

        /** 全天事件在 [newDate] 開始的時間 (Unix 毫秒) */
        val newDateUtcMillis = newDate.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()
    }
}
