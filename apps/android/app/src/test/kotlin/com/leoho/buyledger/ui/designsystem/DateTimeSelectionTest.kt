package com.leoho.buyledger.ui.designsystem

import java.time.Instant
import java.time.ZoneId
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試選擇日期或時間時，其他部分維持原本的值 */
class DateTimeSelectionTest {

    /** 驗證日期選擇器收到的是所在時區的日期，不是 UTC 的日期 */
    @Test
    fun datePickerMillis_台北的凌晨_是台北的日期() {
        // When
        val selectedMillis = datePickerMillis(millis("2026-04-29T16:30:15.123Z"), taipei)

        // Then
        assertEquals(millis("2026-04-30T00:00:00Z"), selectedMillis)
    }

    /** 驗證換日期之後，時、分、秒與毫秒都不變 */
    @Test
    fun replacingDate_換成另一天_時刻不變() {
        // When
        val replaced = replacingDate(
            epochMillis = millis("2026-04-29T16:30:15.123Z"),
            pickedMillis = millis("2026-05-20T00:00:00Z"),
            timeZone = taipei,
        )

        // Then
        assertEquals(millis("2026-05-19T16:30:15.123Z"), replaced)
    }

    /** 驗證選擇原本的日期時，時間完全相同 */
    @Test
    fun replacingDate_選擇同一天_時間不變() {
        // Given
        val original = millis("2026-04-29T16:30:15.123Z")

        // When
        val replaced = replacingDate(original, datePickerMillis(original, taipei), taipei)

        // Then
        assertEquals(original, replaced)
    }

    /** 驗證換時間之後，日期、秒與毫秒都不變 */
    @Test
    fun replacingTime_換成另一個時刻_日期與秒不變() {
        // When
        val replaced = replacingTime(millis("2026-04-29T16:30:15.123Z"), hour = 23, minute = 5, timeZone = taipei)

        // Then
        assertEquals(millis("2026-04-30T15:05:15.123Z"), replaced)
    }

    /** 驗證選到日光節約時間跳過的時刻時往後順延 */
    @Test
    fun replacingTime_日光節約時間跳過的時刻_往後順延() {
        // When
        val replaced = replacingTime(
            epochMillis = millis("2026-03-08T17:00:00Z"),
            hour = 2,
            minute = 30,
            timeZone = ZoneId.of("America/New_York"),
        )

        // Then
        assertEquals(millis("2026-03-08T07:30:00Z"), replaced)
    }

    /**
     * 換成毫秒數
     *
     * @param text ISO 8601 的時間
     * @return Unix 毫秒
     */
    private fun millis(text: String): Long = Instant.parse(text).toEpochMilli()

    /** 測試共用的時區 */
    private companion object {

        /** 比 UTC 早 8 小時 */
        val taipei: ZoneId = ZoneId.of("Asia/Taipei")
    }
}
