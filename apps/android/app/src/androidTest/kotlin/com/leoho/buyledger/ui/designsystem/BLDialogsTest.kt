package com.leoho.buyledger.ui.designsystem

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.overlay.LocalPresentationTracker
import com.leoho.buyledger.ui.overlay.PresentationTracker
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試確認、說明與輸入文字的對話框 */
class BLDialogsTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示對話框的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 記錄對話框是否正在顯示 */
    private val tracker = PresentationTracker()

    /** 對話框是否開啟，由呼叫端決定 */
    private var isOpen by mutableStateOf(true)

    /** 輸入的文字 */
    private var name by mutableStateOf("")

    /** 是否正在儲存 */
    private var isSaving by mutableStateOf(false)

    /** 儲存失敗的原因 */
    private var errorMessage by mutableStateOf<String?>(null)

    /** 依序記下使用者的操作 */
    private val events = mutableListOf<String>()

    /** 驗證返回鍵等於取消，關閉後不再登記為顯示中 */
    @Test
    fun confirm_按返回鍵_等於取消() {
        // Given
        val screen = showConfirmation(BLDialogAction("刪除", isDestructive = true) { events += "delete" })
        screen.waitForText(TITLE)
        assertTrue(screen.onMain { tracker.isPresenting })

        // When
        screen.goBack()

        // Then
        screen.waitUntilGone(TITLE)
        assertEquals(listOf("cancel"), events)
        assertFalse(screen.onMain { tracker.isPresenting })
    }

    /** 驗證有兩個動作時由上而下是兩個動作與取消，字級兩倍時仍然都看得到 */
    @Test
    fun confirm_兩個動作而且字級兩倍_直向排列() {
        // Given
        val screen = showConfirmation(
            BLDialogAction("使用我的修改") { events += "overwrite" },
            BLDialogAction("重新載入", isDestructive = true) { events += "reload" },
        )

        // When
        screen.setFontScale(2f)
        screen.waitForText(TITLE)

        // Then
        val labels = listOf("使用我的修改", "重新載入", CANCEL_LABEL)
        labels.forEach { composeRule.onNodeWithText(it).assertIsDisplayed() }
        for ((upper, lower) in labels.zipWithNext()) {
            assertTrue(screen.bounds(upper).bottom <= screen.bounds(lower).top, "$upper 要在 $lower 上方")
        }
        screen.click("重新載入")
        assertEquals(listOf("reload"), events)
    }

    /** 驗證說明的對話框可以關閉，也可以執行另一個動作 */
    @Test
    fun notice_有另一個動作_動作與關閉各自回報() {
        // Given
        val screen = show {
            BLNoticeDialog(
                title = TITLE,
                message = "請在系統設定允許通知",
                onDismiss = { events += "dismiss" },
                action = BLDialogAction("前往設定") { events += "settings" },
            )
        }
        screen.waitForText(TITLE)

        // When
        screen.click("前往設定")
        screen.click(screen.string(R.string.orders_merge_label_ok))

        // Then
        assertEquals(listOf("settings", "dismiss"), events)
    }

    /** 驗證開啟時直接可以輸入，送出的是輸入的文字 */
    @Test
    fun prompt_開啟後輸入_已經聚焦而且可以送出() {
        // Given
        val screen = showPrompt()
        screen.waitForText(TITLE)
        composeRule.waitUntil(TIMEOUT_MILLIS) { screen.isFocused(FIELD_LABEL) }
        composeRule.onNodeWithText(SUBMIT_LABEL).assertIsNotEnabled()

        // When
        screen.type(FIELD_LABEL, "飾品")
        screen.click(SUBMIT_LABEL)

        // Then
        assertEquals(listOf("submit 飾品"), events)
    }

    /** 驗證儲存中不能輸入、送出與取消，返回鍵也不關閉；失敗後顯示原因並保留輸入 */
    @Test
    fun prompt_儲存中與失敗_不能關閉而且保留輸入() {
        // Given
        name = "飾品"
        isSaving = true
        val screen = showPrompt()
        screen.waitForText(TITLE)

        // When
        screen.goBack()
        val isShownWhileSaving = screen.isShown(TITLE)
        listOf(SUBMIT_LABEL, screen.string(R.string.common_action_cancel)).forEach {
            composeRule.onNodeWithText(it).assertIsNotEnabled()
        }
        composeRule.onNode(hasContentDescription(FIELD_LABEL)).assertIsNotEnabled()
        screen.onMain {
            isSaving = false
            errorMessage = "已經有相同的名稱"
        }

        // Then
        assertTrue(isShownWhileSaving)
        screen.waitForText("已經有相同的名稱")
        assertEquals("飾品", screen.fieldText(FIELD_LABEL))
        assertEquals(emptyList(), events)
    }

    /**
     * 顯示確認的對話框，任何操作都會關閉
     *
     * @param actions 取消以外的動作
     * @return 操作畫面的物件
     */
    private fun showConfirmation(vararg actions: BLDialogAction): ScreenDriver = show {
        BLConfirmDialog(
            title = TITLE,
            message = "這個操作無法復原",
            actions = actions.toList(),
            cancelLabel = CANCEL_LABEL,
            onCancel = {
                events += "cancel"
                isOpen = false
            },
        )
    }

    /**
     * 顯示輸入名稱的對話框
     *
     * @return 操作畫面的物件
     */
    private fun showPrompt(): ScreenDriver = show {
        BLTextPromptDialog(
            title = TITLE,
            message = "新增之後會自動選取",
            value = name,
            onValueChange = { name = it },
            fieldLabel = FIELD_LABEL,
            submitLabel = SUBMIT_LABEL,
            canSubmit = name.isNotBlank(),
            isSaving = isSaving,
            errorMessage = errorMessage,
            onSubmit = { events += "submit $name" },
            onCancel = { events += "cancel" },
        )
    }

    /**
     * 顯示對話框，[isOpen] 是 `false` 時移除
     *
     * @param dialog 對話框
     * @return 操作畫面的物件
     */
    private fun show(dialog: @Composable () -> Unit): ScreenDriver = component.show {
        CompositionLocalProvider(LocalPresentationTracker provides tracker) { if (isOpen) dialog() }
    }

    /** 測試共用的內容 */
    private companion object {

        /** 對話框的標題 */
        const val TITLE = "新增商品類別"

        /** 取消按鈕的文字 */
        const val CANCEL_LABEL = "繼續編輯"

        /** 送出按鈕的文字 */
        const val SUBMIT_LABEL = "送出"

        /** 輸入欄位的標題 */
        const val FIELD_LABEL = "名稱"

        /** 等待取得焦點的上限 */
        const val TIMEOUT_MILLIS = 10_000L
    }
}
