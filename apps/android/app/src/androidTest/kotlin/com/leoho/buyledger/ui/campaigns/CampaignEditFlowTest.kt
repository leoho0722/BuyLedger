package com.leoho.buyledger.ui.campaigns

import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailContent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignFormPhase
import com.leoho.buyledger.testing.FakeCalendarReminders
import com.leoho.buyledger.testing.FakeSystemSettings
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedWriteFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.assertFullyShownBelow
import com.leoho.buyledger.testing.openNewCampaign
import com.leoho.buyledger.testing.titleBarBounds
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.formatDate
import org.junit.Rule
import java.time.LocalDate
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試新增與編輯開團的表單，以及儲存之後建立的提醒 */
class CampaignEditFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "CampaignEditFlowTest")

    /** 驗證新增的表單有開團與結單日期，還沒開啟提醒時沒有提醒的時間 */
    @Test
    fun open_新增開團_顯示兩個日期列而且沒有提醒時間列() {
        // Given／When
        val screen = launchNewCampaign()

        // Then
        assertTrue(screen.isShown(screen.string(R.string.campaigns_detail_label_opening_date)))
        assertTrue(screen.isShown(screen.string(R.string.campaigns_detail_label_close_date)))
        assertFalse(screen.isShown(screen.string(R.string.campaigns_detail_label_reminder_time)))
    }

    // spectra-scenario: campaign-calendar-reminder / Disabling the toggle clears the reminder intent
    /** 驗證開啟提醒才出現日期與時間，關閉之後隱藏 */
    @Test
    fun toggleReminder_開啟訂購提醒_出現提醒時間列() {
        // Given
        val screen = launchNewCampaign()
        val reminderTime = screen.string(R.string.campaigns_detail_label_reminder_time)

        // When
        toggleReminder(screen)
        screen.waitForText(reminderTime)
        val showsDate = screen.isShown(screen.string(R.string.campaigns_edit_reminder_date))
        toggleReminder(screen)

        // Then
        assertTrue(showsDate, "沒有提醒的日期")
        screen.waitUntilGone(reminderTime)
    }

    /** 驗證在選擇器選好的結單日期顯示在表單上，開團日期不變 */
    @Test
    fun pickDate_更改結單日期_只有那一列改變() {
        // Given
        val screen = launchNewCampaign()
        val closeDate = LocalDate.of(2026, 4, 15)

        // When
        screen.scrollAndClick(screen.string(R.string.campaigns_detail_label_close_date))
        composeRule.pickDate(screen, closeDate)

        // Then
        composeRule.waitForValue(
            label = screen.string(R.string.campaigns_detail_label_close_date),
            value = formDate(screen, closeDate),
        )
        composeRule.waitForValue(
            label = screen.string(R.string.campaigns_detail_label_opening_date),
            value = formDate(screen, LocalDate.of(2026, 4, 30)),
        )
    }

    // spectra-scenario: keyboard-dismissal-paths / Opening a date dialog on Android hides the keyboard
    /** 驗證輸入名稱中點開團日期時開啟日期對話框，欄位清除焦點、鍵盤收起，已經輸入的名稱保留 */
    @Test
    fun pickDate_輸入名稱中點開團日期_收起鍵盤而且名稱保留() {
        // Given
        val screen = launchNewCampaign()
        val label = screen.string(R.string.orders_detail_label_campaign_name)
        val done = screen.string(R.string.common_action_button_done)
        enterName(screen, NEW_NAME)
        val wasFocused = screen.isFocused(label)

        // When
        // 不先捲動：捲動內容本身就會清除焦點
        screen.click(screen.string(R.string.campaigns_detail_label_opening_date))
        screen.waitForText(done)
        screen.waitUntil { !screen.isKeyboardShown() }
        val dialogCount = composeRule.onAllNodes(isDialog()).fetchSemanticsNodes().size
        val isFocusedUnderDialog = screen.isFocused(label)
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(done)

        // Then
        assertTrue(wasFocused, "點日期之前沒有在輸入名稱")
        assertEquals(1, dialogCount, "沒有開啟日期對話框")
        assertFalse(isFocusedUnderDialog, "開啟日期對話框後名稱欄位仍有焦點")
        assertFalse(screen.isKeyboardShown(), "關閉日期對話框後鍵盤又出現")
        assertEquals(NEW_NAME, screen.fieldText(label))
    }

    // spectra-scenario: sheet-nested-presentation / The reminder time is picked in a dialog on Android
    /** 驗證提醒時間在表單上方的對話框選取，完成後對話框關閉而且表單顯示選好的時間 */
    @Test
    fun pickTime_點提醒時間_以對話框選取並回填() {
        // Given
        val screen = launchNewCampaign()
        val reminderTime = screen.string(R.string.campaigns_detail_label_reminder_time)
        val done = screen.string(R.string.common_action_button_done)
        // 新開團的提醒預設是結單日 (今天) 上午 9 點
        val picked = LocalDate
            .of(2026, 4, 30)
            .atTime(10, 35)
            .atZone(SeedFixtures.TIME_ZONE)
            .toInstant()
        toggleReminder(screen)
        screen.waitForText(reminderTime)

        // When
        screen.scrollAndClick(reminderTime)
        screen.waitForText(done)
        val dialogCount = composeRule.onAllNodes(isDialog()).fetchSemanticsNodes().size
        clickClockNumber(10)
        // 選了小時之後鐘面換成分鐘
        clickClockNumber(35)
        screen.click(done)
        screen.waitUntilGone(done)

        // Then
        assertEquals(1, dialogCount, "沒有開啟時間對話框")
        composeRule.onAllNodes(isDialog()).assertCountEquals(0)
        composeRule.waitForValue(
            label = reminderTime,
            value = formatDate(picked.toEpochMilli(), DateStyle.TIME, SeedFixtures.TIME_ZONE, screen.locale),
        )
    }

    // spectra-scenario: campaign-management / Create a campaign
    /** 驗證輸入名稱並儲存之後，清單出現進行中的開團 */
    @Test
    fun save_輸入名稱_列表出現開團() {
        // Given
        val screen = launchNewCampaign()

        // When
        enterName(screen, NEW_NAME)
        save(screen)

        // Then
        waitForFormClosed(screen)
        screen.waitForText(NEW_NAME)
        assertTrue(screen.isShown(screen.string(R.string.common_general_label_active)))
    }

    // spectra-scenario: campaign-management / Duplicate name is rejected before any write
    /** 驗證名稱和其他開團相同時不儲存，表單說明原因 */
    @Test
    fun save_名稱重複_表單顯示原因而且不關閉() {
        // Given
        val screen = launchNewCampaign(SeedProfile.CAMPAIGNS_WITH_ORDERS)

        // When
        enterName(screen, SeedFixtures.Campaigns.KOREA_NAME)
        save(screen)

        // Then
        screen.waitForText(R.string.campaigns_edit_message_another_campaign_already)
        assertTrue(screen.isShown(screen.string(R.string.campaigns_list_label_add_campaign)), "表單關閉了")
    }

    /** 驗證系統字級兩倍而且名稱欄在畫面外時，名稱欄與名稱重複的原因會捲到標題列下方，整段都看得到 */
    @Test
    fun save_字級兩倍而且名稱重複_捲到標題列下方的原因() {
        // Given
        val screen = launchNewCampaign(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        val nameLabel = screen.string(R.string.orders_detail_label_campaign_name)
        val notesLabel = screen.string(R.string.orders_detail_label_notes)
        val reason = screen.string(R.string.campaigns_edit_message_another_campaign_already)
        screen.setFontScale(2f)
        // 橫向而且多了提醒的兩列時，放不下整張表單
        screen.rotate()
        screen.waitForDescription(nameLabel)
        enterName(screen, SeedFixtures.Campaigns.KOREA_NAME)
        hideKeyboard(screen)
        toggleReminder(screen)
        composeRule.onNode(hasSetTextAction() and hasContentDescription(notesLabel)).performScrollTo()
        composeRule.onNode(hasSetTextAction() and hasContentDescription(nameLabel)).assertIsNotDisplayed()

        // When
        save(screen)
        screen.waitForText(reason)
        composeRule.waitForIdle()

        // Then
        val titleBar = composeRule.titleBarBounds(screen.string(R.string.campaigns_list_label_add_campaign))
        composeRule.assertFullyShownBelow(SeedFixtures.Campaigns.KOREA_NAME, titleBar)
        composeRule.assertFullyShownBelow(reason, titleBar)
    }

    // spectra-scenario: campaign-write-ordering / A failed save keeps the form open
    /** 驗證寫入失敗時表單留著輸入的內容，只在表單上說明原因，不另外跳出通知 */
    @Test
    fun save_寫入失敗_表單保留輸入並顯示原因() {
        // Given
        val screen = launchNewCampaign(faults = failingCampaignWrites)

        // When
        enterName(screen, NEW_NAME)
        save(screen)

        // Then
        screen.waitForText(R.string.campaigns_general_message_campaign_save_failed)
        assertNoNoticeAppears(screen)
        assertEquals(NEW_NAME, screen.fieldText(screen.string(R.string.orders_detail_label_campaign_name)))
    }

    /** 驗證寫入失敗後捨棄輸入，清單仍然沒有開團，也不再通知儲存失敗 */
    @Test
    fun discard_寫入失敗後捨棄_回到空列表() {
        // Given
        val screen = launchNewCampaign(faults = failingCampaignWrites)
        enterName(screen, NEW_NAME)
        save(screen)
        screen.waitForText(R.string.campaigns_general_message_campaign_save_failed)

        // When
        screen.clickDescription(screen.string(R.string.common_action_cancel))
        screen.waitForText(R.string.campaigns_edit_message_campaign_has_unsaved)
        screen.click(screen.string(R.string.orders_list_label_discard_changes))

        // Then
        waitForFormClosed(screen)
        screen.waitForText(R.string.orders_edit_label_no_campaigns)
        assertNoNoticeAppears(screen)
        assertFalse(screen.isShown(NEW_NAME), "清單有沒寫入的開團")
    }

    /** 驗證開團已在別處修改時不儲存，說明原因並保留輸入，載入最新內容之後欄位是別處的內容 */
    @Test
    fun save_開團已在別處修改_保留輸入而且可以載入最新內容() {
        // Given
        val screen = launchKoreaForm()
        val label = screen.string(R.string.orders_detail_label_campaign_name)
        val problem = screen.string(R.string.common_general_message_content_changed_elsewhere)
        screen.replaceText(label, NEW_NAME)
        changeKoreaElsewhere(screen)

        // When
        save(screen)
        screen.waitForText(problem)
        val keptName = screen.fieldText(label)
        screen.scrollAndClick(screen.string(R.string.common_general_label_load_latest_content))
        screen.waitUntilGone(problem)
        screen.waitForDescription(label)

        // Then
        assertEquals(NEW_NAME, keptName)
        assertEquals(OTHER_NAME, screen.fieldText(label))
        assertEquals(OTHER_NOTES, screen.fieldText(screen.string(R.string.orders_detail_label_notes)))
    }

    /** 驗證開團已在別處刪除時說明原因並保留輸入，不能再儲存，也沒有載入最新內容的按鈕 */
    @Test
    fun save_開團已在別處刪除_說明原因而且不能載入() {
        // Given
        val screen = launchKoreaForm()
        val label = screen.string(R.string.orders_detail_label_campaign_name)
        screen.replaceText(label, NEW_NAME)
        deleteKoreaElsewhere(screen)

        // When
        save(screen)

        // Then
        screen.waitForText(R.string.common_general_message_content_removed_elsewhere)
        assertFalse(screen.isShown(screen.string(R.string.common_general_label_load_latest_content)), "還可以載入")
        assertEquals(NEW_NAME, screen.fieldText(label))
        composeRule.onNodeWithText(screen.string(R.string.orders_edit_button_save)).assertIsNotEnabled()
    }

    // spectra-scenario: android-app / Going back from a changed campaign form
    /** 驗證輸入名稱之後返回時先詢問，選擇繼續編輯後內容還在 */
    @Test
    fun goBack_有修改_詢問後可以繼續編輯() {
        // Given
        val screen = launchNewCampaign()
        val question = screen.string(R.string.campaigns_edit_message_campaign_has_unsaved)
        enterName(screen, NEW_NAME)
        hideKeyboard(screen)

        // When
        screen.goBack()
        screen.waitForText(question)
        screen.click(screen.string(R.string.orders_list_label_keep_editing))
        screen.waitUntilGone(question)

        // Then
        assertEquals(NEW_NAME, screen.fieldText(screen.string(R.string.orders_detail_label_campaign_name)))
    }

    // spectra-scenario: android-app / Going back from an unchanged form
    /** 驗證沒有修改時返回直接關閉表單 */
    @Test
    fun goBack_沒有修改_直接關閉() {
        // Given
        val screen = launchNewCampaign()

        // When
        screen.goBack()

        // Then
        waitForFormClosed(screen)
        assertFalse(screen.isShown(screen.string(R.string.campaigns_edit_message_campaign_has_unsaved)))
    }

    /** 驗證輸入中轉成橫向再轉回直向，名稱與焦點都還在，每次都可以接著輸入，最後也可以儲存 */
    @Test
    fun rotate_輸入草稿_名稱與焦點保留而且可以續打() {
        // Given
        val screen = launchNewCampaign(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        val label = screen.string(R.string.orders_detail_label_campaign_name)
        screen.type(label, "五月日本")
        // 旋轉的方向，以及旋轉之前已經輸入的名稱
        val rotations = listOf<Pair<() -> Unit, String>>(
            screen::rotate to "五月日本",
            screen::rotateBack to "五月日本團",
        )

        rotations.forEach { (rotate, draft) ->
            // When
            rotate()
            screen.waitForDescription(label)
            val restoredName = screen.fieldText(label)
            val isFocusRestored = screen.isFocused(label)
            screen.type(label, "團")

            // Then
            assertEquals(draft, restoredName)
            assertTrue(isFocusRestored, "旋轉之後沒有焦點")
            assertEquals(draft + "團", screen.fieldText(label))
        }
        composeRule.onNodeWithText(screen.string(R.string.orders_edit_button_save)).assertIsEnabled()
    }

    // spectra-scenario: android-app / Another form is not restored
    /** 驗證改了名稱還沒儲存時行程終止，回到同一張表單只顯示已保存的名稱 */
    @Test
    fun simulateProcessDeath_改了名稱還沒儲存_表單顯示已保存的名稱() {
        // Given
        val screen = launchKoreaForm()
        val label = screen.string(R.string.orders_detail_label_campaign_name)
        screen.replaceText(label, NEW_NAME)
        val draft = screen.fieldText(label)
        // 測試以重建 Activity 模擬行程終止，有焦點的欄位會像旋轉一樣保存輸入，所以先離開欄位
        hideKeyboard(screen)

        // When
        app.simulateProcessDeath()
        screen.waitForDescription(label)

        // Then
        assertEquals(NEW_NAME, draft)
        assertTrue(screen.isShown(screen.string(R.string.campaigns_list_label_edit_campaign)), "表單沒有開著")
        assertEquals(SeedFixtures.Campaigns.KOREA_NAME, screen.fieldText(label))
    }

    // spectra-scenario: campaign-calendar-reminder / Access denied surfaces an alert
    // spectra-scenario: android-app / Denied permission
    /** 驗證沒有行事曆權限時開團照常儲存，表單關閉後說明原因並可以前往設定，再存一團時也會再說明一次 */
    @Test
    fun save_行事曆權限被拒_表單關閉後顯示通知() {
        // Given
        val calendar = FakeCalendarReminders(grantedAccess = CalendarAccess.DENIED, isDetermined = false)
        val settings = FakeSystemSettings()
        val screen = launch(SeedProfile.EMPTY, calendar, settings)
        val title = screen.string(R.string.campaigns_general_label_calendar_access_required)

        listOf(NEW_NAME, "六月韓國團").forEachIndexed { index, name ->
            // When
            screen.openNewCampaign()
            enterName(screen, name)
            toggleReminder(screen)
            save(screen)

            // Then
            waitForFormClosed(screen)
            screen.waitForText(title)
            assertTrue(screen.isShown(screen.string(R.string.campaigns_general_message_allow_calendar_access)))
            assertTrue(screen.isShown(name), "開團沒有儲存")
            assertEquals(emptyMap(), calendar.reminders)

            screen.click(screen.string(R.string.orders_general_label_open_settings))
            screen.waitUntilGone(title)
            screen.waitUntil { settings.openCount == index + 1 }
        }
    }

    // spectra-scenario: campaign-calendar-reminder / Event save failure reports a creation failure
    // spectra-scenario: campaign-calendar-reminder / Granted access does not route to the denial path
    /** 驗證有權限但是建立失敗時，說明沒有建立提醒，不要求權限 */
    @Test
    fun save_提醒建立失敗_說明沒有建立而不是權限() {
        // Given
        val calendar = FakeCalendarReminders(creationFailure = CalendarReminderCreation.Failed)
        val screen = launchNewCampaign(calendar = calendar)

        // When
        enterName(screen, NEW_NAME)
        toggleReminder(screen)
        save(screen)

        // Then
        waitForFormClosed(screen)
        screen.waitForText(R.string.campaigns_general_message_reminder_creation_failed)
        assertFalse(screen.isShown(screen.string(R.string.campaigns_general_label_calendar_access_required)))
        assertFalse(screen.isShown(screen.string(R.string.orders_general_label_open_settings)))
    }

    // spectra-scenario: campaign-calendar-reminder / No writable calendar is not a permission message
    /** 驗證沒有可以寫入的行事曆時，說明的是行事曆而不是權限 */
    @Test
    fun save_沒有可以寫入的行事曆_說明原因() {
        // Given
        val calendar = FakeCalendarReminders(creationFailure = CalendarReminderCreation.NoWritableCalendar)
        val screen = launchNewCampaign(calendar = calendar)

        // When
        enterName(screen, NEW_NAME)
        toggleReminder(screen)
        save(screen)

        // Then
        waitForFormClosed(screen)
        screen.waitForText(R.string.campaigns_general_message_no_writable_calendar)
        assertFalse(screen.isShown(screen.string(R.string.campaigns_general_label_calendar_access_required)))
    }

    // spectra-scenario: campaign-calendar-reminder / Detail view shows the reminder when one exists
    /** 驗證有權限時建立一個提醒，回到詳情看得到提醒的時間 */
    @Test
    fun save_行事曆已授權_建立提醒並回到詳情() {
        // Given
        val calendar = FakeCalendarReminders()
        val screen = launch(SeedProfile.CAMPAIGNS_WITH_ORDERS, calendar)

        // When
        screen.addKoreaReminder()

        // Then
        val reminder = calendar.reminders.values.single()
        assertEquals(SeedFixtures.Campaigns.KOREA_ID, reminder.campaignId)
        assertEquals(SeedFixtures.Campaigns.KOREA_NAME, reminder.campaignName)
        val reminderTime = LocalDate
            .of(2026, 5, 7)
            .atTime(9, 0)
            .atZone(SeedFixtures.TIME_ZONE)
            .toInstant()
        composeRule.waitForValue(
            label = screen.string(R.string.campaigns_detail_label_order_reminder),
            value = formatDate(
                epochMillis = reminderTime.toEpochMilli(),
                style = DateStyle.SHORT_DATE_TIME,
                timeZone = SeedFixtures.TIME_ZONE,
                locale = screen.locale,
            ),
        )
    }

    /**
     * 開啟 App
     *
     * @param profile 種子的組合
     * @param calendar 行事曆提醒
     * @param systemSettings 開啟系統設定
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @return 停在總覽的畫面
     */
    private fun launch(
        profile: SeedProfile,
        calendar: CalendarReminderScheduler = FakeCalendarReminders(),
        systemSettings: SystemSettingsOpener = FakeSystemSettings(),
        faults: LedgerFaults = LedgerFaults(),
    ): ScreenDriver = app.launch(profile, calendar = calendar, systemSettings = systemSettings, faults = faults)

    /**
     * 開啟 App 與新增開團的表單
     *
     * @param profile 種子的組合
     * @param calendar 行事曆提醒
     * @param faults 帳本的讀取與寫入要發生的失敗
     * @return 顯示著空白表單的畫面
     */
    private fun launchNewCampaign(
        profile: SeedProfile = SeedProfile.EMPTY,
        calendar: CalendarReminderScheduler = FakeCalendarReminders(),
        faults: LedgerFaults = LedgerFaults(),
    ): ScreenDriver = launch(profile, calendar, faults = faults).also { it.openNewCampaign() }

    /**
     * 開啟 App 與四月韓國團的編輯表單
     *
     * @return 顯示著已保存內容的表單的畫面
     */
    private fun launchKoreaForm(): ScreenDriver = launch(SeedProfile.CAMPAIGNS_WITH_ORDERS).also {
        it.openKoreaCampaign()
        it.editShownCampaign()
    }

    /**
     * 在別處把四月韓國團的名稱與備註改成 [OTHER_NAME] 與 [OTHER_NOTES] 並儲存，不經過畫面
     *
     * @param screen 開著正式 App 的畫面
     */
    private fun changeKoreaElsewhere(screen: ScreenDriver) {
        val environment = app.process.dependencies.environment
        val store = screen.onMain { environment.makeCampaignEditFormStore(SeedFixtures.Campaigns.KOREA_ID) }
        screen.waitUntil { store.state.value.phase == CampaignFormPhase.READY }
        screen.onMain {
            store.send(CampaignEditFormIntent.NameChanged(OTHER_NAME))
            store.send(CampaignEditFormIntent.NotesChanged(OTHER_NOTES))
            store.send(CampaignEditFormIntent.SaveTapped)
        }
        // 寫入成功才會送出
        screen.waitUntil { CampaignEditFormOutput.Saved in store.takeOutputs() }
        screen.onMain { store.close() }
    }

    /**
     * 在別處刪除四月韓國團，不經過畫面
     *
     * @param screen 開著正式 App 的畫面
     */
    private fun deleteKoreaElsewhere(screen: ScreenDriver) {
        val environment = app.process.dependencies.environment
        val store = screen.onMain {
            environment.makeCampaignDetailStore(SeedFixtures.Campaigns.KOREA_ID, isShowingUnpaidOnly = false)
        }
        screen.waitUntil { store.state.value.content is CampaignDetailContent.Loaded }
        screen.onMain {
            store.send(CampaignDetailIntent.DeleteTapped)
            store.send(CampaignDetailIntent.ConfirmationAccepted)
        }
        // 刪除成功才會要求關閉
        screen.waitUntil { CampaignDetailOutput.CloseRequested in store.takeOutputs() }
        screen.onMain { store.close() }
    }

    /**
     * 輸入開團的名稱
     *
     * @param screen 顯示著空白表單的畫面
     * @param name 要輸入的名稱
     */
    private fun enterName(screen: ScreenDriver, name: String) {
        screen.type(screen.string(R.string.orders_detail_label_campaign_name), name)
    }

    /**
     * 切換訂購提醒的開關
     *
     * @param screen 顯示著表單的畫面
     */
    private fun toggleReminder(screen: ScreenDriver) {
        screen.scrollAndClick(screen.string(R.string.campaigns_detail_label_order_reminder))
    }

    /**
     * 在開著的時間對話框點鐘面上的一個數字；鐘面的數字只有朗讀說明，說明依語言而不同，所以只比對數字
     *
     * @param number 目前的鐘面上只有一個說明含有它的數字
     */
    private fun clickClockNumber(number: Int) {
        val clockNumber = hasContentDescription(number.toString(), substring = true) and
            hasClickAction() and
            hasAnyAncestor(isDialog())
        composeRule.waitUntil("鐘面上有 $number", CLOCK_TIMEOUT_MILLIS) {
            composeRule.onAllNodes(clockNumber).fetchSemanticsNodes().size == 1
        }
        composeRule.onNode(clockNumber).performClick()
    }

    /**
     * 點擊儲存
     *
     * @param screen 顯示著表單的畫面
     */
    private fun save(screen: ScreenDriver) {
        screen.click(screen.string(R.string.orders_edit_button_save))
    }

    /**
     * 等到新增開團的表單關閉
     *
     * @param screen 正在關閉表單的畫面
     */
    private fun waitForFormClosed(screen: ScreenDriver) {
        screen.waitUntilGone(screen.string(R.string.campaigns_list_label_add_campaign))
    }

    /**
     * 經過一段時間之後，確認沒有跳出操作失敗的通知，也沒有其他對話框；表單本身不是對話框
     *
     * @param screen 顯示著表單或清單的畫面
     */
    private fun assertNoNoticeAppears(screen: ScreenDriver) {
        assertTrue(screen.staysHidden(screen.string(R.string.orders_list_label_operation_failed)), "跳出了失敗的通知")
        composeRule.onAllNodes(isDialog()).assertCountEquals(0)
    }

    /**
     * 收起螢幕鍵盤，之後的返回操作才會交給 App
     *
     * @param screen 正在輸入名稱的畫面
     */
    private fun hideKeyboard(screen: ScreenDriver) {
        screen.finishTyping(screen.string(R.string.orders_detail_label_campaign_name))
    }

    /**
     * 表單上顯示的日期
     *
     * @param screen 決定語言的畫面
     * @param date 日期
     * @return 顯示的文字
     */
    private fun formDate(screen: ScreenDriver, date: LocalDate): String {
        val start = date.atStartOfDay(SeedFixtures.TIME_ZONE).toInstant().toEpochMilli()
        return formatDate(start, DateStyle.DAY_TITLE_WITH_YEAR, SeedFixtures.TIME_ZONE, screen.locale)
    }

    /** 測試共用的資料 */
    private companion object {

        /** 新開團的名稱 */
        const val NEW_NAME = "五月日本團"

        /** 在別處改成的名稱，和表單輸入的不同 */
        const val OTHER_NAME = "四月首爾團"

        /** 在別處改成的備註 */
        const val OTHER_NOTES = "改到五月出貨"

        /** 等鐘面出現的上限 */
        const val CLOCK_TIMEOUT_MILLIS = 10_000L

        /** 讓開團的每次寫入都失敗 */
        val failingCampaignWrites: LedgerFaults
            get() = LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.CAMPAIGN))
    }
}
