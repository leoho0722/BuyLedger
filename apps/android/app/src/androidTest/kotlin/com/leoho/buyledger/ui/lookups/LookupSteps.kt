package com.leoho.buyledger.ui.lookups

import androidx.annotation.StringRes
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isPopup
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.format.formatCount

/*
 * 主檔管理的測試共用的步驟
 */

/** 等待畫面更新的上限 */
private const val LOOKUP_TIMEOUT_MILLIS = 10_000L

/**
 * 清單上方的筆數
 *
 * @receiver 開著正式 App 的畫面
 * @param count 項目的數量
 * @return 畫面會顯示的文字
 */
internal fun ScreenDriver.itemCountTitle(count: Int): String =
    activity.resources.getQuantityString(R.plurals.orders_lookup_label_items_created, count, formatCount(count))

/**
 * 從標題列的新增鍵開啟新增表單
 *
 * @receiver 顯示著主檔清單的畫面
 * @param actionId 新增鍵朗讀的字串資源
 */
internal fun ScreenDriver.openAddForm(@StringRes actionId: Int) {
    clickDescription(string(actionId))
    waitForDescription(string(R.string.common_action_cancel))
}

/**
 * 從一列的選單開啟編輯或重新命名的表單
 *
 * @receiver 顯示著主檔清單的畫面
 * @param name 那一列的名稱
 * @param actionId 選單裡修改動作的字串資源
 */
internal fun ScreenDriver.editRow(name: String, @StringRes actionId: Int = R.string.common_action_button_edit) {
    openRowMenu(name)
    click(string(actionId))
    waitForDescription(string(R.string.common_action_cancel))
}

/**
 * 從一列的選單選刪除，等到刪除確認出現
 *
 * @receiver 顯示著主檔清單的畫面
 * @param name 那一列的名稱
 */
internal fun ScreenDriver.requestDeletion(name: String) {
    openRowMenu(name)
    click(string(R.string.common_action_button_delete))
    waitForText(string(R.string.orders_lookup_message_delete_cannot_be_undone, name))
}

/**
 * 從一列的選單選刪除並確認
 *
 * @receiver 顯示著主檔清單的畫面
 * @param name 那一列的名稱
 */
internal fun ScreenDriver.deleteRow(name: String) {
    requestDeletion(name)
    click(string(R.string.common_action_button_delete))
}

/**
 * 按下表單標題列的取消
 *
 * @receiver 開著表單的畫面
 */
internal fun ScreenDriver.cancelForm() {
    clickDescription(string(R.string.common_action_cancel))
}

/**
 * 取消有輸入的表單並確定捨棄
 *
 * @receiver 開著表單的畫面
 * @param formTitle 表單的標題，用來確認已經關閉
 */
internal fun ScreenDriver.discardForm(formTitle: String) {
    cancelForm()
    val discardLabel = string(R.string.orders_list_label_discard_changes)
    waitForText(discardLabel)
    click(discardLabel)
    waitUntilGone(formTitle)
}

/**
 * 捲動到一列並開啟它的選單
 *
 * @receiver 顯示著主檔清單的畫面
 * @param name 那一列的名稱
 */
private fun ScreenDriver.openRowMenu(name: String) {
    scrollListTo(name)
    clickDescription(string(R.string.lookups_row_actions, name))
}

/**
 * 等到清單有一列，朗讀的分類或補充也相同
 *
 * @receiver 讀取畫面內容的規則
 * @param name 那一列的名稱
 * @param description 朗讀的分類或補充
 */
internal fun ComposeTestRule.waitForRow(name: String, description: String) {
    val row = hasText(name) and hasStateDescription(description)
    waitUntil("清單有「$name」($description)", LOOKUP_TIMEOUT_MILLIS) {
        onAllNodes(row).fetchSemanticsNodes().isNotEmpty()
    }
}

/**
 * 捲動到以說明朗讀的按鈕再點擊
 *
 * @receiver 讀取畫面內容的規則
 * @param description 按鈕的說明
 */
internal fun ComposeTestRule.revealAndClickDescription(description: String) {
    onNode(hasContentDescription(description) and hasClickAction()).performScrollTo().performClick()
}

/**
 * 開啟表單裡一列的選單並選一個值；已經是這個值時只關閉選單
 *
 * @receiver 讀取畫面內容的規則
 * @param label 那一列的名稱
 * @param option 要選的值
 * @param index 同名的列裡由上而下的第幾個，從 0 開始
 */
internal fun ComposeTestRule.chooseInMenuRow(
    label: String,
    option: String,
    index: Int = 0,
) {
    onAllNodes(hasText(label) and hasClickAction())[index].performScrollTo().performClick()
    // 列本身可能也顯示這個值，所以只看選單
    onNode(hasText(option) and hasClickAction() and hasAnyAncestor(isPopup())).performClick()
    waitForIdle()
}
