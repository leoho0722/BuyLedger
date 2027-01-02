package com.leoho.buyledger.ui.designsystem

import android.content.res.Configuration
import android.view.ContextThemeWrapper
import androidx.compose.material3.DatePickerDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.viewinterop.AndroidView
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import org.junit.Rule
import java.time.ZoneId
import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNotNull
import kotlin.time.Instant

/** 測試選擇日期與時間後送出的時間 */
class BLDateTimeDialogsTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示選擇器的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 選擇器是否開啟，由呼叫端決定 */
    private var isOpen by mutableStateOf(true)

    /** 使用者完成的時間 */
    private val pickedTimes = mutableListOf<Instant>()

    /** 使用者取消的次數 */
    private var dismissCount = 0

    /** 驗證選擇另一天後只換日期，台北時間的時刻不變 */
    @OptIn(ExperimentalMaterial3Api::class)
    @Test
    fun date_選擇另一天_只換日期() {
        // Given
        val screen = show { BLDatePickerDialog(original.toEpochMilliseconds(), taipei, ::pick, ::dismiss) }
        val locale = screen.locale
        val pickedDate = Instant.parse("2026-04-15T00:00:00Z").toEpochMilliseconds()
        val dayLabel = DatePickerDefaults.dateFormatter().formatDate(pickedDate, locale, forContentDescription = true)

        // When
        composeRule.onNode(hasText(assertNotNull(dayLabel), substring = true) and hasClickAction()).performClick()
        screen.click(screen.string(R.string.common_action_button_done))

        // Then
        assertEquals(listOf(Instant.parse("2026-04-14T16:30:15Z")), pickedTimes)
    }

    /** 驗證裝置的語言是 App 不支援的韓文時，選擇日期的標題、選取的日期與月份都使用畫面的正體中文 */
    @OptIn(ExperimentalMaterial3Api::class)
    @Test
    fun date_裝置的語言不支援_全部使用畫面的語言() {
        // Given
        val formatter = DatePickerDefaults.dateFormatter()
        val selectedDate = Instant.parse("2026-04-30T00:00:00Z").toEpochMilliseconds()

        // When
        val screen = show {
            DeviceLanguageContent(Locale.KOREA) {
                BLDatePickerDialog(original.toEpochMilliseconds(), taipei, ::pick, ::dismiss)
            }
        }

        // Then
        screen.waitForText(assertNotNull(formatter.formatMonthYear(selectedDate, Locale.TAIWAN)))
        composeRule.onNodeWithText(assertNotNull(formatter.formatDate(selectedDate, Locale.TAIWAN))).assertExists()
        composeRule.onNodeWithText("選取日期").assertExists()
    }

    /** 驗證裝置使用英國的英文時，選取的日期維持英國的順序 */
    @OptIn(ExperimentalMaterial3Api::class)
    @Test
    fun date_裝置的語言和畫面相同_使用裝置的地區() {
        // Given
        val selectedDate = Instant.parse("2026-04-30T00:00:00Z").toEpochMilliseconds()

        // When
        val screen = show {
            DeviceLanguageContent(Locale.UK) {
                BLDatePickerDialog(original.toEpochMilliseconds(), taipei, ::pick, ::dismiss)
            }
        }

        // Then
        screen.waitForText("30 Apr 2026")
        assertNotEquals("30 Apr 2026", DatePickerDefaults.dateFormatter().formatDate(selectedDate, Locale.ENGLISH))
    }

    /** 驗證裝置的語言是 App 不支援的韓文時，選擇時間的標題與小時的說明使用畫面的正體中文 */
    @Test
    fun time_裝置的語言不支援_使用畫面的語言() {
        // When
        val screen = show {
            DeviceLanguageContent(Locale.KOREA) {
                BLTimePickerDialog(original.toEpochMilliseconds(), taipei, ::pick, ::dismiss)
            }
        }

        // Then
        screen.waitForText("選取時間")
        composeRule.onNodeWithContentDescription("選取小時").assertExists()
    }

    /** 驗證沒有更改就完成時，日期與時間都和原本相同 */
    @Test
    fun done_沒有更改_時間不變() {
        // Given
        var isPickingTime by mutableStateOf(false)
        val screen = show {
            if (isPickingTime) {
                BLTimePickerDialog(original.toEpochMilliseconds(), taipei, ::pick, ::dismiss)
            } else {
                BLDatePickerDialog(original.toEpochMilliseconds(), taipei, ::pick, ::dismiss)
            }
        }
        val done = screen.string(R.string.common_action_button_done)

        // When
        screen.waitForText(done)
        screen.click(done)
        screen.onMain { isPickingTime = true }
        composeRule.waitForIdle()
        screen.click(done)

        // Then
        assertEquals(listOf(original, original), pickedTimes)
    }

    /** 驗證返回鍵等於取消，不送出時間 */
    @Test
    fun dismiss_按返回鍵_不送出時間() {
        // Given
        val screen = show { BLTimePickerDialog(original.toEpochMilliseconds(), taipei, ::pick, ::dismiss) }
        val done = screen.string(R.string.common_action_button_done)
        screen.waitForText(done)

        // When
        screen.goBack()

        // Then
        screen.waitUntilGone(done)
        assertEquals(1, dismissCount)
        assertEquals(emptyList(), pickedTimes)
    }

    /**
     * 記下完成的時間
     *
     * @param epochMillis 選擇的時間
     */
    private fun pick(epochMillis: Long) {
        pickedTimes += Instant.fromEpochMilliseconds(epochMillis)
    }

    /** 記下取消並關閉 */
    private fun dismiss() {
        dismissCount++
        isOpen = false
    }

    /**
     * 讓內容與它開啟的對話框都像在只設定這個語言的裝置上
     *
     * 對話框會重新讀取所在畫面的設定，只覆寫目前組合的設定不會影響它
     *
     * @param locale 裝置的語言
     * @param content 要顯示的內容
     */
    @Composable
    private fun DeviceLanguageContent(locale: Locale, content: @Composable () -> Unit) {
        AndroidView(
            factory = { context ->
                val configuration = Configuration(context.resources.configuration).apply { setLocale(locale) }
                val deviceContext = ContextThemeWrapper(context, R.style.Theme_BuyLedger).apply {
                    applyOverrideConfiguration(configuration)
                }
                ComposeView(deviceContext).apply { setContent(content) }
            },
        )
    }

    /**
     * 顯示選擇器，取消後移除
     *
     * @param dialog 選擇日期或時間的對話框
     * @return 操作畫面的物件
     */
    private fun show(dialog: @Composable () -> Unit): ScreenDriver = component.show { if (isOpen) dialog() }

    /** 測試共用的時間 */
    private companion object {

        /** 台北時間是 4 月 30 日 0 時 30 分，UTC 還是前一天 */
        val original = Instant.parse("2026-04-29T16:30:15Z")

        /** 顯示日期的時區 */
        val taipei: ZoneId = ZoneId.of("Asia/Taipei")
    }
}
