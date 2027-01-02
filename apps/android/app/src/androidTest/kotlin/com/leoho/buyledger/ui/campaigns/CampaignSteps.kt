package com.leoho.buyledger.ui.campaigns

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isPopup
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.clickDay
import com.leoho.buyledger.testing.openCampaign
import com.leoho.buyledger.ui.components.BLTestTags
import java.time.LocalDate

/*
 * 開團的測試共用的步驟
 */

/** 等待畫面更新的上限 */
private const val CAMPAIGN_TIMEOUT_MILLIS = 10_000L

/**
 * 從清單開啟四月韓國團，等到客戶分貨出現
 *
 * @receiver 開著正式 App 的畫面，開團分頁停在清單
 */
internal fun ScreenDriver.openKoreaCampaign() {
    openCampaign(SeedFixtures.Campaigns.KOREA_ID)
    waitForText(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER)
}

/**
 * 選擇詳情「更多」選單的一項
 *
 * @receiver 顯示著開團詳情的畫面
 * @param action 選項的文字
 */
internal fun ScreenDriver.chooseCampaignAction(action: String) {
    clickDescription(string(R.string.common_action_label_more))
    click(action)
}

/**
 * 從詳情開啟編輯表單，等到欄位出現
 *
 * @receiver 顯示著開團詳情的畫面
 */
internal fun ScreenDriver.editShownCampaign() {
    chooseCampaignAction(string(R.string.campaigns_list_label_edit_campaign))
    waitForDescription(string(R.string.orders_detail_label_campaign_name))
}

/**
 * 儲存編輯表單，等它關閉
 *
 * @receiver 顯示著開團編輯表單的畫面，下方是詳情
 */
internal fun ScreenDriver.saveEditedCampaign() {
    click(string(R.string.orders_edit_button_save))
    waitUntilGone(string(R.string.campaigns_list_label_edit_campaign))
}

/**
 * 替四月韓國團開啟訂購提醒並儲存，停在它的詳情；時間是預設的結單日上午 9 點 (2026 年 5 月 7 日)
 *
 * @receiver 開著正式 App 的畫面，開團分頁停在清單
 */
internal fun ScreenDriver.addKoreaReminder() {
    openKoreaCampaign()
    editShownCampaign()
    scrollAndClick(string(R.string.campaigns_detail_label_order_reminder))
    saveEditedCampaign()
    // 提醒在表單關閉之後才建立，詳情有這一列代表已經完成
    waitForText(string(R.string.campaigns_detail_label_order_reminder))
}

/**
 * 點擊選單的一項；清單的列也可以點擊而且有相同的文字，所以只找選單裡的
 *
 * @receiver 讀取畫面內容的規則
 * @param text 選項的文字
 */
internal fun ComposeTestRule.clickMenuItem(text: String) {
    onNode(hasText(text) and hasClickAction() and hasAnyAncestor(isPopup())).performClick()
}

/**
 * 等到一列顯示指定的值，名稱與值朗讀成一個元素
 *
 * @receiver 讀取畫面內容的規則
 * @param label 那一列的名稱
 * @param value 顯示的值
 */
internal fun ComposeTestRule.waitForValue(label: String, value: String) {
    waitUntil("$label 是 $value", CAMPAIGN_TIMEOUT_MILLIS) {
        onAllNodes(hasText(label) and hasText(value)).fetchSemanticsNodes().isNotEmpty()
    }
}

/**
 * 清單上一個開團朗讀的全部文字，依朗讀的順序
 *
 * @receiver 讀取畫面內容的規則
 * @param campaignId 開團的識別碼，那一列要已經出現
 * @return 每一段文字
 */
internal fun ComposeTestRule.campaignRowTexts(campaignId: String): List<String> =
    onNodeWithTag(BLTestTags.campaign(campaignId))
        .fetchSemanticsNode()
        .config[SemanticsProperties.Text]
        .map { it.text }

/**
 * 在開著的日期選擇器選一天並完成
 *
 * @receiver 讀取畫面內容的規則
 * @param screen 顯示著選擇器的畫面
 * @param date 要選的日期，要在選擇器目前顯示的月份
 */
internal fun ComposeTestRule.pickDate(screen: ScreenDriver, date: LocalDate) {
    val done = screen.string(R.string.common_action_button_done)
    screen.waitForText(done)
    clickDay(date, screen.locale)
    screen.click(done)
    screen.waitUntilGone(done)
}
