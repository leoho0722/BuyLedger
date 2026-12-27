package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlinx.coroutines.test.runTest

/** 測試包裝函式把平台丟出的錯誤轉成結果 */
class CalendarReminderSchedulerTest {

    /** 驗證平台丟出錯誤時分別回報拒絕、建立失敗與移除失敗 */
    @Test
    fun 包裝函式_平台丟出錯誤_轉成對應的失敗() = runTest {
        // Given
        val scheduler = ThrowingScheduler()

        // When
        val access = scheduler.requestAccessOrDenied()
        val creation = scheduler.addReminderOrFailure(CalendarReminder("C1", "日本連線", 0, 540))
        val isRemoved = scheduler.removeReminderOrFailure("C1", "event-1")

        // Then
        assertEquals(CalendarAccess.DENIED, access)
        assertEquals(CalendarReminderCreation.Failed, creation)
        assertFalse(isRemoved)
    }

    /** 每個等待的呼叫都丟出錯誤的平台 */
    private class ThrowingScheduler : CalendarReminderScheduler {

        /**
         * 還沒有詢問過
         *
         * @return [CalendarAccess.NOT_DETERMINED]
         */
        override fun access(): CalendarAccess = CalendarAccess.NOT_DETERMINED

        /**
         * 丟出錯誤
         *
         * @return 不會返回
         */
        override suspend fun requestAccess(): CalendarAccess = error("platform")

        /**
         * 丟出錯誤
         *
         * @param reminder 沒有使用
         * @return 不會返回
         */
        override suspend fun addReminder(reminder: CalendarReminder): CalendarReminderCreation = error("platform")

        /**
         * 丟出錯誤
         *
         * @param campaignId 沒有使用
         * @param eventIdentifier 沒有使用
         * @return 不會返回
         */
        override suspend fun removeReminder(campaignId: String, eventIdentifier: String): Boolean = error("platform")
    }
}
