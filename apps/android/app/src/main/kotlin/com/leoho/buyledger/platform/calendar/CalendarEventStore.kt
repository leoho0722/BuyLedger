package com.leoho.buyledger.platform.calendar

import android.content.ContentProviderOperation
import android.content.ContentResolver
import android.content.ContentUris
import android.provider.CalendarContract
import android.util.Log

/** 以識別碼查詢事件的結果 */
internal sealed interface CalendarEventLookup {

    /**
     * 事件存在
     *
     * @property packageName 事件上標記的 App；沒有標記時為 `null`
     * @property campaignId 事件上標記的開團；不是這個 App 建立的事件可能是任何內容
     */
    data class Found(val packageName: String?, val campaignId: String?) : CalendarEventLookup

    /** 事件不存在，或已經刪除、等待同步 */
    data object Missing : CalendarEventLookup

    /** 讀取失敗 */
    data object Failed : CalendarEventLookup
}

/** 讀寫系統行事曆的內容；要先取得權限，不可在主執行緒呼叫，失敗時不丟出例外 */
internal interface CalendarEventStore {

    /**
     * 列出裝置上的行事曆
     *
     * @return 所有行事曆，包含不能寫入的；讀取失敗時為 `null`
     */
    fun calendars(): List<DeviceCalendar>?

    /**
     * 新增事件與它的提示，並標記事件屬於這個 App 的哪一個開團；兩者一起成功或失敗
     *
     * @param calendarId 放事件的行事曆
     * @param fields 事件與提示的內容
     * @return 事件的識別碼；沒有新增成功時為 `null`，行事曆不變
     */
    fun insertEvent(calendarId: Long, fields: CalendarEventFields): Long?

    /**
     * 查詢事件
     *
     * @param eventId 事件的識別碼
     * @return 事件的標記，或沒有這個事件
     */
    fun find(eventId: Long): CalendarEventLookup

    /**
     * 刪除事件與它的提示
     *
     * @param eventId 事件的識別碼
     * @return 事件不在行事曆時為 `true`，包含原本就不存在；刪除失敗時為 `false`
     */
    fun delete(eventId: Long): Boolean
}

/**
 * 以系統的行事曆資料讀寫
 *
 * @property contentResolver 存取行事曆資料
 * @property packageName 這個 App 的套件名稱，標記在事件上
 */
internal class ContentResolverCalendarEventStore(
    private val contentResolver: ContentResolver,
    private val packageName: String,
) : CalendarEventStore {

    /**
     * 列出裝置上的行事曆
     *
     * @return 所有行事曆；讀取失敗時為 `null`
     */
    override fun calendars(): List<DeviceCalendar>? = resultOrNull("讀取行事曆") {
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
            CalendarContract.Calendars.IS_PRIMARY,
            CalendarContract.Calendars.VISIBLE,
        )
        contentResolver.query(CalendarContract.Calendars.CONTENT_URI, projection, null, null, null)?.use { cursor ->
            buildList {
                while (cursor.moveToNext()) {
                    add(
                        DeviceCalendar(
                            id = cursor.getLong(0),
                            accessLevel = cursor.getInt(1),
                            isPrimary = cursor.getInt(2) != 0,
                            isVisible = cursor.getInt(3) != 0,
                        ),
                    )
                }
            }
        }
    }

    /**
     * 新增全天事件與通知形式的提示；放在同一批，行事曆會在同一個交易寫入，中途結束也不會留下沒有提示的事件
     *
     * @param calendarId 放事件的行事曆
     * @param fields 事件與提示的內容
     * @return 事件的識別碼；沒有新增成功時為 `null`
     */
    override fun insertEvent(calendarId: Long, fields: CalendarEventFields): Long? = resultOrNull("新增事件與提示") {
        val event = ContentProviderOperation
            .newInsert(CalendarContract.Events.CONTENT_URI)
            .withValue(CalendarContract.Events.CALENDAR_ID, calendarId)
            .withValue(CalendarContract.Events.TITLE, fields.title)
            .withValue(CalendarContract.Events.ALL_DAY, 1)
            .withValue(CalendarContract.Events.EVENT_TIMEZONE, "UTC")
            .withValue(CalendarContract.Events.DTSTART, fields.startUtcMillis)
            .withValue(CalendarContract.Events.DTEND, fields.endUtcMillis)
            .withValue(CalendarContract.Events.CUSTOM_APP_PACKAGE, packageName)
            .withValue(CalendarContract.Events.CUSTOM_APP_URI, fields.campaignId)
            .build()
        val reminder = ContentProviderOperation
            .newInsert(CalendarContract.Reminders.CONTENT_URI)
            // 同一批裡第一個操作新增的事件
            .withValueBackReference(CalendarContract.Reminders.EVENT_ID, 0)
            .withValue(CalendarContract.Reminders.MINUTES, fields.reminderMinutes)
            .withValue(CalendarContract.Reminders.METHOD, CalendarContract.Reminders.METHOD_ALERT)
            .build()
        val results = contentResolver.applyBatch(CalendarContract.AUTHORITY, arrayListOf(event, reminder))
        results.first().uri?.let(ContentUris::parseId)
    }

    /**
     * 查詢事件上的標記
     *
     * @param eventId 事件的識別碼
     * @return 事件的標記；已經刪除、等待同步的事件視為不存在
     */
    override fun find(eventId: Long): CalendarEventLookup {
        val projection = arrayOf(
            CalendarContract.Events.DELETED,
            CalendarContract.Events.CUSTOM_APP_PACKAGE,
            CalendarContract.Events.CUSTOM_APP_URI,
        )
        val lookup = resultOrNull("查詢事件") {
            contentResolver.query(eventUri(eventId), projection, null, null, null)?.use { cursor ->
                if (cursor.moveToFirst() && cursor.getInt(0) == 0) {
                    CalendarEventLookup.Found(packageName = cursor.getString(1), campaignId = cursor.getString(2))
                } else {
                    CalendarEventLookup.Missing
                }
            }
        }
        return lookup ?: CalendarEventLookup.Failed
    }

    /**
     * 刪除事件；沒有刪到任何一筆時，事件原本就不存在
     *
     * @param eventId 事件的識別碼
     * @return 刪除失敗時為 `false`
     */
    override fun delete(eventId: Long): Boolean =
        resultOrNull("刪除事件") { contentResolver.delete(eventUri(eventId), null, null) } != null

    /**
     * 一個事件的位址
     *
     * @param eventId 事件的識別碼
     * @return 位址
     */
    private fun eventUri(eventId: Long) = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, eventId)

    /**
     * 執行一次讀寫，失敗時留下紀錄
     *
     * @param T 結果的型別
     * @param operation 進行的工作，寫在紀錄裡
     * @param block 讀寫行事曆
     * @return 結果；沒有結果或丟出例外時為 `null`
     */
    private fun <T : Any> resultOrNull(operation: String, block: () -> T?): T? = try {
        block().also { if (it == null) Log.w(TAG, "${operation}沒有結果") }
    } catch (exception: Exception) {
        // 行事曆由另一個 App 提供，可能傳回各種例外；訊息可能帶有事件的內容，只記錄類別
        Log.w(TAG, "${operation}失敗：${exception::class.java.simpleName}")
        null
    }

    /** 記錄使用的常數 */
    private companion object {

        /** 系統 log 的標籤 */
        const val TAG = "CalendarEventStore"
    }
}
