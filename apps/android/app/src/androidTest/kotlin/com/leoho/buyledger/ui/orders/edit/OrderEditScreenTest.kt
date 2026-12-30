package com.leoho.buyledger.ui.orders.edit

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditNumber
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditProblem
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.designsystem.ComponentRule
import com.leoho.buyledger.ui.format.UNAVAILABLE_TEXT
import org.junit.Rule
import java.time.ZoneOffset
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試訂單表單在讀取失敗、儲存中、衝突與儲存失敗時的內容 */
class OrderEditScreenTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示表單的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 表單的內容 */
    private var content by mutableStateOf(sampleOrderEditContent(OrderEditPhase.Editing))

    /** 畫面送出的意圖，依先後排列 */
    private val intents = mutableListOf<OrderEditIntent>()

    /** 驗證每一種沒有儲存的原因各有自己的說明，看過之後通知一次 */
    @Test
    fun problem_每一種原因_顯示各自的說明而且可以關閉() {
        // Given
        val screen = showForm()
        val messageIds = mapOf(
            OrderEditProblem.SAVE_FAILED to R.string.orders_general_message_order_save_failed,
            OrderEditProblem.MERGE_FAILED to R.string.orders_general_message_merged_order_save_failed,
            OrderEditProblem.PHOTO_UNAVAILABLE to R.string.orders_edit_message_photo_unavailable,
            OrderEditProblem.OPTION_NOT_ADDED to R.string.orders_edit_message_option_not_added,
        )
        assertEquals(OrderEditProblem.entries.toSet(), messageIds.keys)

        for ((problem, messageId) in messageIds) {
            // When
            screen.onMain { content = content.copy(problem = problem) }
            screen.waitForText(messageId)
            screen.click(screen.string(R.string.orders_merge_label_ok))
            screen.onMain { content = content.copy(problem = null) }

            // Then
            screen.waitUntilGone(screen.string(messageId))
        }
        assertEquals(List<OrderEditIntent>(messageIds.size) { OrderEditIntent.ProblemDismissed }, intents)
    }

    /** 驗證讀取失敗時可以重試或關閉，沒有儲存按鈕 */
    @Test
    fun loadFailed_點重試再關閉_各通知一次() {
        // Given
        content = sampleOrderEditContent(OrderEditPhase.LoadFailed).copy(editor = null)
        val screen = showForm()

        // When
        screen.click(screen.string(R.string.common_action_button_retry))
        screen.clickDescription(screen.string(R.string.common_action_label_close))

        // Then
        assertEquals(listOf(OrderEditIntent.RetryRequested, OrderEditIntent.CancelTapped), intents)
        assertFalse(screen.isShown(screen.string(R.string.orders_edit_button_save)))
    }

    /** 驗證儲存中不能再儲存、關閉或加入照片 */
    @Test
    fun saving_儲存中_不能再儲存或關閉() {
        // Given
        content = sampleOrderEditContent(OrderEditPhase.Saving)

        // When
        val screen = showForm()

        // Then
        val controls = listOf(
            hasText(screen.string(R.string.orders_edit_button_save)),
            hasContentDescription(screen.string(R.string.common_action_cancel)),
            hasText(screen.string(R.string.orders_edit_label_add_photos)),
        )
        for (control in controls) composeRule.onNode(control and hasClickAction()).assertIsNotEnabled()
    }

    /** 驗證有讀不懂的金額時不能儲存，否則會寫回錯誤的內容 */
    @Test
    fun save_金額讀不懂_不能儲存() {
        // Given
        val editor = sampleOrderEditEditor()
        val form = editor.form.copy(chargedAmount = OrderEditNumber(text = "abc", value = "abc"))
        content = content.copy(editor = editor.copy(form = form))

        // When
        val screen = showForm()

        // Then
        val saveLabel = screen.string(R.string.orders_edit_button_save)
        composeRule.onNode(hasText(saveLabel) and hasClickAction()).assertIsNotEnabled()
    }

    /** 驗證每一種不同的欄位都列出，沒有內容的一邊顯示「—」，兩個選擇各通知一次 */
    @Test
    fun conflict_每一種欄位_都列出而且可以選擇() {
        // Given
        val fields = sampleConflictFields()
        content = sampleOrderEditContent(OrderEditPhase.Conflict(fields))
        val screen = showForm()

        // When
        val texts = screen.texts
        screen.scrollAndClick(screen.string(R.string.orders_edit_button_continue_with_latest))
        screen.scrollAndClick(screen.string(R.string.orders_edit_button_discard_my_changes))

        // Then
        val currentLabel = screen.string(R.string.orders_edit_label_conflict_current)
        assertEquals(fields.size, texts.count { it == currentLabel })
        // 類別、費用與照片的其中一邊沒有內容
        assertEquals(3, texts.count { it == UNAVAILABLE_TEXT })
        assertEquals(listOf(OrderEditIntent.ConflictContinueTapped, OrderEditIntent.ConflictDiscardTapped), intents)
    }

    /**
     * 顯示表單與它的確認框和通知，照片一律讀不到
     *
     * @return 操作畫面的物件
     */
    private fun showForm(): ScreenDriver = component.show {
        OrderEditScreen(
            content = content,
            timeZone = ZoneOffset.UTC,
            loadPhoto = { _, _ -> null },
            onIntent = { intents += it },
            onDateClick = {},
            onAddPhotos = {},
            onPhotoClick = {},
        )
        OrderEditDialogs(
            content = content,
            isDraftLost = false,
            onIntent = { intents += it },
            onLostDraftDismiss = {},
        )
    }
}
