package com.leoho.buyledger.ui.aisummary

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryFailure
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryIntent
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryPhase
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryState
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.designsystem.ComponentRule
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 AI 摘要在每一種進度顯示的內容與動作 */
class AISummarySheetTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示摘要的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 目前的摘要與進度 */
    private var state by mutableStateOf(AISummaryState(summaryText = "", phase = AISummaryPhase.Streaming))

    /** 依序記下畫面送出的意圖 */
    private val intents = mutableListOf<AISummaryIntent>()

    /** 資料傳送的揭露 */
    private val ScreenDriver.disclosure: String
        get() = string(R.string.ai_summary_message_current_lists_product)

    /** 還沒收到文字時的說明 */
    private val ScreenDriver.analyzingText: String
        get() = string(R.string.ai_summary_label_ai_analyzing_item)

    /** 還在收取文字的說明 */
    private val ScreenDriver.generatingText: String
        get() = string(R.string.ai_summary_label_generating)

    /** 內容由 AI 產生的提醒 */
    private val ScreenDriver.aiNotice: String
        get() = string(R.string.ai_summary_message_content_generated_ai)

    // spectra-scenario: telemetry-transparency / The summary screen discloses the transfer
    /** 驗證從還沒收到文字、收取中、完成到失敗，都看得到送出的內容與去向 */
    @Test
    fun disclosure_每一種進度_都看得到() {
        // Given
        val screen = showSheet()
        val states = listOf(
            AISummaryState(summaryText = "", phase = AISummaryPhase.Streaming),
            AISummaryState(SUMMARY, AISummaryPhase.Streaming),
            AISummaryState(SUMMARY, AISummaryPhase.Finished(isTruncated = false)),
            AISummaryState(summaryText = "", phase = AISummaryPhase.Failed(AISummaryFailure.EmptySummary)),
        )

        states.forEach { shownState ->
            // When
            screen.onMain { state = shownState }

            // Then
            composeRule.onNodeWithText(screen.disclosure).assertIsDisplayed()
        }
    }

    /** 驗證還沒收到文字時只說明正在分析，收到之後改成摘要與產生中 */
    @Test
    fun streaming_收到第一段文字_分析中換成摘要與產生中() {
        // Given
        val screen = showSheet()
        assertTrue(screen.isShown(screen.analyzingText))
        assertFalse(screen.isShown(screen.generatingText))

        // When
        screen.onMain { state = AISummaryState(SUMMARY, AISummaryPhase.Streaming) }

        // Then
        screen.waitForText(HEADING)
        assertTrue(screen.isShown(screen.generatingText))
        assertFalse(screen.isShown(screen.analyzingText))
        assertFalse(screen.isShown(screen.aiNotice))
    }

    /** 驗證摘要以標題與清單顯示，標題朗讀成標題，看不到 Markdown 的記號 */
    @Test
    fun finished_標題與清單_依區塊顯示而且標題可以朗讀() {
        // Given
        state = AISummaryState(SUMMARY, AISummaryPhase.Finished(isTruncated = false))

        // When
        val screen = showSheet()

        // Then
        composeRule.onNodeWithText(HEADING).assert(SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading))
        assertTrue(screen.isShown("熱門品項：粉底液 12 件"))
        assertTrue(screen.isShown("自然色最多"))
        assertTrue(screen.isShown(screen.aiNotice))
        assertFalse(screen.isShown(screen.generatingText))
        assertFalse(screen.isShown(screen.string(R.string.ai_summary_message_ai_summary_time_limit_reached)))
    }

    /** 驗證達到時間上限時保留收到的內容，說明已經截斷，不再顯示產生中 */
    @Test
    fun finished_達到時間上限_保留內容並說明已截斷() {
        // Given
        state = AISummaryState(SUMMARY, AISummaryPhase.Finished(isTruncated = true))

        // When
        val screen = showSheet()

        // Then
        assertTrue(screen.isShown(HEADING))
        assertTrue(screen.isShown(screen.string(R.string.ai_summary_message_ai_summary_time_limit_reached)))
        assertTrue(screen.isShown(screen.aiNotice))
        assertFalse(screen.isShown(screen.generatingText))
    }

    /** 驗證失敗時不顯示已經收到的部分，說明原因並可以重試 */
    @Test
    fun failed_已經收到部分文字_只顯示原因而且可以重試() {
        // Given
        state = AISummaryState(SUMMARY, AISummaryPhase.Failed(AISummaryFailure.Service(NetworkFailure.Transport)))
        val screen = showSheet()

        // When
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        assertTrue(screen.isShown(screen.string(R.string.ai_summary_label_summary_failed)))
        assertTrue(screen.isShown(screen.string(R.string.ai_summary_message_connection_problem_occurred)))
        assertFalse(screen.isShown(HEADING))
        assertFalse(screen.isShown(screen.generatingText))
        assertEquals(listOf<AISummaryIntent>(AISummaryIntent.RetryRequested), intents)
    }

    /** 驗證後端不再提供時說明目前無法使用，不提供重試，仍可以關閉 */
    @Test
    fun failed_後端不再提供_不顯示重試而且可以關閉() {
        // Given
        state = AISummaryState(summaryText = "", phase = AISummaryPhase.Failed(AISummaryFailure.NotOffered))
        val screen = showSheet()

        // When
        screen.click(screen.string(R.string.common_action_label_close))

        // Then
        assertTrue(screen.isShown(screen.string(R.string.ai_summary_message_summaries_unavailable)))
        assertFalse(screen.isShown(screen.string(R.string.common_action_button_retry)))
        assertEquals(listOf<AISummaryIntent>(AISummaryIntent.CloseTapped), intents)
    }

    /** 驗證自己的金鑰被拒絕時說明到哪裡更換，更換之後可以重試 */
    @Test
    fun failed_自己的金鑰被拒絕_說明到設定更換而且可以重試() {
        // Given
        state = AISummaryState(summaryText = "", phase = AISummaryPhase.Failed(AISummaryFailure.OwnKeyRejected))
        val screen = showSheet()

        // When
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        assertTrue(screen.isShown(screen.string(R.string.ai_summary_message_own_key_rejected)))
        assertEquals(listOf<AISummaryIntent>(AISummaryIntent.RetryRequested), intents)
    }

    /** 驗證摘要很長時只捲動摘要，揭露與關閉按鈕一直看得到 */
    @Test
    fun scroll_摘要很長_揭露與關閉按鈕留在原位() {
        // Given
        val longSummary = SUMMARY + (1..60).joinToString(separator = "\n", prefix = "\n") { "- 第 $it 項商品" }
        state = AISummaryState(longSummary, AISummaryPhase.Finished(isTruncated = false))
        val screen = showSheet()

        // When
        composeRule.onNodeWithText(screen.aiNotice).performScrollTo()

        // Then
        composeRule.onNodeWithText(screen.aiNotice).assertIsDisplayed()
        composeRule.onNodeWithText(screen.disclosure).assertIsDisplayed()
        screen.click(screen.string(R.string.common_action_label_close))
        assertEquals(listOf<AISummaryIntent>(AISummaryIntent.CloseTapped), intents)
    }

    /** 驗證系統字級兩倍時整頁一起捲動，最後的提醒捲動得到，關閉按鈕一直看得到 */
    @Test
    fun scroll_字級兩倍_整頁捲動而且關閉按鈕看得到() {
        // Given
        state = AISummaryState(SUMMARY, AISummaryPhase.Finished(isTruncated = true))
        val screen = showSheet(fontScale = 2f)

        // When
        composeRule.onNodeWithText(screen.aiNotice).performScrollTo()

        // Then
        composeRule.onNodeWithText(screen.aiNotice).assertIsDisplayed()
        composeRule.onNodeWithText(screen.string(R.string.common_action_label_close)).assertIsDisplayed()
        composeRule.onNodeWithText(screen.disclosure).performScrollTo().assertIsDisplayed()
    }

    /**
     * 顯示 AI 摘要的內容；送出的意圖只記下來，不改變進度
     *
     * @param fontScale 字級的倍率
     * @return 操作畫面的物件
     */
    private fun showSheet(fontScale: Float = 1f): ScreenDriver = component.show(fontScale) {
        AISummarySheet(state = state, onIntent = { intents += it })
    }

    /** 測試共用的內容 */
    private companion object {

        /** 摘要的標題，不含 Markdown 的記號 */
        const val HEADING = "商品明細總結"

        /** 有標題、清單與下一層項目的摘要 */
        const val SUMMARY = "## $HEADING\n\n- **熱門品項**：粉底液 12 件\n  - 自然色最多"
    }
}
