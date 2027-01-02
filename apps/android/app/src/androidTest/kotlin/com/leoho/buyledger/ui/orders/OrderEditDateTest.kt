package com.leoho.buyledger.ui.orders

import android.text.format.DateFormat
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performClick
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.clickDay
import org.junit.Rule
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import kotlin.test.Test
import kotlin.test.assertEquals
import androidx.compose.material3.R as MaterialR

/** 測試訂單表單先選日期再選時間的訂購日期 */
class OrderEditDateTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderEditDateTest")

    /** 驗證選好日期之後接著選時間，儲存的日期與時間都是新選的 */
    @Test
    fun pickOrderDate_先選日期再選時間_日期與時間都更新() {
        // Given
        val screen = launchOrder()

        // When
        screen.pickDay(NEW_DATE)
        screen.pickTime(NEW_TIME)
        screen.saveForm()

        // Then
        assertEquals(LocalDateTime.of(NEW_DATE, NEW_TIME), screen.readOrderDate())
    }

    /** 驗證選好日期之後取消選時間，新的日期仍保留，時間維持原本的 */
    @Test
    fun pickOrderDate_選時間時取消_保留新的日期與原本的時間() {
        // Given
        val screen = launchOrder()
        val done = screen.string(R.string.common_action_button_done)

        // When
        screen.pickDay(NEW_DATE)
        screen.waitForDescription(screen.hourDescription(NEW_TIME.hour))
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(done)
        screen.saveForm()

        // Then
        assertEquals(LocalDateTime.of(NEW_DATE, ORIGINAL_TIME), screen.readOrderDate())
    }

    /** 驗證選日期時旋轉裝置，仍停在選日期的畫面 */
    @Test
    fun rotate_選日期時_仍停在選日期的畫面() {
        // Given
        val screen = launchOrder()
        val done = screen.string(R.string.common_action_button_done)
        screen.scrollAndClick(screen.string(R.string.orders_edit_label_order_date))
        screen.waitForText(done)

        // When
        screen.rotate()

        // Then
        screen.waitForText(done)
    }

    /**
     * 開啟一筆訂單的編輯表單，訂購日期是 2026 年 4 月 30 日的零時
     *
     * @return 顯示著編輯表單的畫面
     */
    private fun launchOrder(): ScreenDriver =
        app.launch(SeedProfile.MINIMAL_ORDERS).also { it.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY) }

    /**
     * 開啟訂購日期，選一天並完成；之後會接著顯示選擇時間的畫面
     *
     * @receiver 顯示著訂單表單的畫面
     * @param date 要選的日期，要和目前的訂購日期同一個月
     */
    private fun ScreenDriver.pickDay(date: LocalDate) {
        val done = string(R.string.common_action_button_done)
        scrollAndClick(string(R.string.orders_edit_label_order_date))
        waitForText(done)
        composeRule.clickDay(date, locale)
        click(done)
    }

    /**
     * 在鐘面依序選時與分並完成；選好時之後，鐘面會自己換成分
     *
     * @receiver 剛選好訂購日期的畫面
     * @param time 要選的時間；要在上午，分是 5 的倍數
     */
    private fun ScreenDriver.pickTime(time: LocalTime) {
        val done = string(R.string.common_action_button_done)
        val hour = hourDescription(time.hour)
        val minute = string(MaterialR.string.m3c_time_picker_minute_suffix, time.minute)
        waitForDescription(hour)
        clickClockNumber(hour)
        waitForDescription(minute)
        clickClockNumber(minute)
        click(done)
        waitUntilGone(done)
    }

    /**
     * 點擊鐘面上的一個數字
     *
     * @param description 數字朗讀的說明
     */
    private fun clickClockNumber(description: String) {
        composeRule.onNode(hasContentDescription(description) and hasClickAction()).performClick()
        composeRule.waitForIdle()
    }

    /**
     * 鐘面上一個小時朗讀的說明，依裝置使用 12 或 24 小時制
     *
     * @receiver 開著正式 App 的畫面
     * @param hour 小時，1 到 11
     * @return 朗讀的說明
     */
    private fun ScreenDriver.hourDescription(hour: Int): String = string(
        if (DateFormat.is24HourFormat(activity)) {
            MaterialR.string.m3c_time_picker_hour_24h_suffix
        } else {
            MaterialR.string.m3c_time_picker_hour_suffix
        },
        hour,
    )

    /**
     * 讀取帳本裡這筆訂單的訂購日期
     *
     * @receiver 已經儲存表單的畫面
     * @return 種子時區的日期與時間
     */
    private fun ScreenDriver.readOrderDate(): LocalDateTime {
        val form = readOrder(app.process, SeedFixtures.Orders.MINIMAL_TODAY).form
        return LocalDateTime.ofInstant(Instant.ofEpochMilli(form.dateEpochMillis), SeedFixtures.TIME_ZONE)
    }

    /** 測試使用的日期與時間 */
    private companion object {

        /** 新的日期，和原本的訂購日期同一個月 */
        val NEW_DATE: LocalDate = LocalDate.of(2026, 4, 15)

        /** 新的時間，時與分都和原本不同 */
        val NEW_TIME: LocalTime = LocalTime.of(3, 30)

        /** 種子資料原本的時間 */
        val ORIGINAL_TIME: LocalTime = LocalTime.MIDNIGHT
    }
}
