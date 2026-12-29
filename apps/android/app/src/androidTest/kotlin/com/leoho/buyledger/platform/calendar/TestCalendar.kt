package com.leoho.buyledger.platform.calendar

import android.Manifest
import android.content.ContentProvider
import android.content.ContentProviderOperation
import android.content.ContentProviderResult
import android.content.ContentResolver
import android.content.ContentUris
import android.content.ContentValues
import android.database.Cursor
import android.net.Uri
import android.provider.CalendarContract
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.platform.ActivityBridge
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.StateFlow
import java.time.ZoneId
import kotlin.test.assertEquals
import kotlin.test.assertNotNull

/**
 * 測試在裝置上自己建立的本機行事曆，用完連同事件刪除；受測的程式只看得到它，不會寫進裝置上其他的行事曆
 *
 * 建立時由測試工具允許讀寫行事曆，之後不撤銷，因為撤銷會結束測試的行程
 */
internal class TestCalendar : AutoCloseable {

    /** 測試的工具 */
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    /** 受測 App 的 context */
    private val context = instrumentation.targetContext

    /** 存取行事曆資料 */
    private val contentResolver = context.contentResolver

    /** 這個行事曆的識別碼 */
    private val calendarId: Long

    init {
        listOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR).forEach {
            instrumentation.uiAutomation.grantRuntimePermission(context.packageName, it)
        }
        // 上一次中斷時可能留下行事曆
        close()
        calendarId = insertCalendar()
    }

    /** 正式的讀寫方式，但是只看得到這個行事曆 */
    val store: CalendarEventStore = makeStore(contentResolver)

    /**
     * 建立正式的讀寫方式，但是只看得到這個行事曆
     *
     * @param resolver 存取行事曆資料；要讓寫入中途失敗時，換成測試的替身
     * @return 讀寫方式
     */
    fun makeStore(resolver: ContentResolver): CalendarEventStore {
        val systemStore = ContentResolverCalendarEventStore(resolver, context.packageName)
        return object : CalendarEventStore by systemStore {

            /**
             * 只列出測試的行事曆
             *
             * @return 一個行事曆，內容由系統讀到；讀取失敗時為 `null`
             */
            override fun calendars(): List<DeviceCalendar>? = systemStore.calendars()?.filter { it.id == calendarId }
        }
    }

    /**
     * 建立把提醒寫進這個行事曆的正式實作
     *
     * @param timeZone 判定提醒是哪一天的時區
     * @param events 讀寫行事曆的方式，由 [makeStore] 建立
     * @return 已經有權限的實作
     */
    fun makeScheduler(timeZone: StateFlow<ZoneId>, events: CalendarEventStore = store): CalendarReminderScheduler =
        DeviceCalendarReminderScheduler(
            permission = DeviceCalendarPermission(context, ActivityBridge()),
            events = events,
            packageName = context.packageName,
            timeZone = timeZone,
            ioDispatcher = Dispatchers.IO,
        )

    /**
     * 讀取行事曆裡的事件
     *
     * @return 還沒刪除的事件，依建立的順序
     */
    fun events(): List<TestCalendarEvent> {
        val projection = arrayOf(
            CalendarContract.Events._ID,
            CalendarContract.Events.TITLE,
            CalendarContract.Events.ALL_DAY,
            CalendarContract.Events.EVENT_TIMEZONE,
            CalendarContract.Events.DTSTART,
            CalendarContract.Events.DTEND,
        )
        val selection = "${CalendarContract.Events.CALENDAR_ID} = ? AND ${CalendarContract.Events.DELETED} = 0"
        val cursor = contentResolver.query(
            CalendarContract.Events.CONTENT_URI,
            projection,
            selection,
            arrayOf(calendarId.toString()),
            CalendarContract.Events._ID,
        )
        return assertNotNull(cursor, "讀不到事件").use {
            buildList {
                while (it.moveToNext()) {
                    val id = it.getLong(0)
                    add(
                        TestCalendarEvent(
                            id = id,
                            title = it.getString(1),
                            isAllDay = it.getInt(2) == 1,
                            timeZoneId = it.getString(3),
                            startUtcMillis = it.getLong(4),
                            endUtcMillis = it.getLong(5),
                            reminderMinutes = reminderMinutes(id),
                        ),
                    )
                }
            }
        }
    }

    /**
     * 把一個事件換成使用者自己的事件，和帳本還原到另一台裝置之後相同：識別碼一樣，但不是這個 App 建立的
     *
     * @param eventId 事件的識別碼
     */
    fun replaceWithForeignEvent(eventId: Long) {
        val values = ContentValues().apply {
            put(CalendarContract.Events.TITLE, FOREIGN_TITLE)
            putNull(CalendarContract.Events.CUSTOM_APP_PACKAGE)
            putNull(CalendarContract.Events.CUSTOM_APP_URI)
        }
        val uri = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, eventId)
        assertEquals(1, contentResolver.update(uri, values, null, null), "事件沒有換掉")
        assertEquals(CalendarEventLookup.Found(packageName = null, campaignId = null), store.find(eventId))
    }

    /**
     * 系統替一個事件排定的提示時間
     *
     * @param eventId 事件的識別碼
     * @return Unix 毫秒；系統只排定一天之內的提示，還沒排定時是空的
     */
    fun scheduledAlarmTimes(eventId: Long): List<Long> {
        val cursor = contentResolver.query(
            CalendarContract.CalendarAlerts.CONTENT_URI,
            arrayOf(CalendarContract.CalendarAlerts.ALARM_TIME),
            "${CalendarContract.CalendarAlerts.EVENT_ID} = ?",
            arrayOf(eventId.toString()),
            null,
        )
        return assertNotNull(cursor, "讀不到排定的提示").use {
            buildList { while (it.moveToNext()) add(it.getLong(0)) }
        }
    }

    /** 刪除測試的行事曆，事件與提示由系統一起刪除 */
    override fun close() {
        contentResolver.delete(calendarsUri, "${CalendarContract.Calendars.ACCOUNT_NAME} = ?", arrayOf(ACCOUNT_NAME))
    }

    /**
     * 建立可以寫入而且有顯示的本機行事曆
     *
     * @return 新的識別碼
     */
    private fun insertCalendar(): Long {
        val values = ContentValues().apply {
            put(CalendarContract.Calendars.ACCOUNT_NAME, ACCOUNT_NAME)
            put(CalendarContract.Calendars.ACCOUNT_TYPE, CalendarContract.ACCOUNT_TYPE_LOCAL)
            put(CalendarContract.Calendars.OWNER_ACCOUNT, ACCOUNT_NAME)
            put(CalendarContract.Calendars.NAME, ACCOUNT_NAME)
            put(CalendarContract.Calendars.CALENDAR_DISPLAY_NAME, ACCOUNT_NAME)
            put(CalendarContract.Calendars.CALENDAR_COLOR, 0)
            put(CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL, CalendarContract.Calendars.CAL_ACCESS_OWNER)
            put(CalendarContract.Calendars.VISIBLE, 1)
            put(CalendarContract.Calendars.SYNC_EVENTS, 1)
        }
        return ContentUris.parseId(assertNotNull(contentResolver.insert(calendarsUri, values), "沒有建立行事曆"))
    }

    /**
     * 讀取一個事件的提示
     *
     * @param eventId 事件的識別碼
     * @return 在事件開始前幾分鐘提示
     */
    private fun reminderMinutes(eventId: Long): List<Int> {
        val projection = arrayOf(CalendarContract.Reminders.MINUTES)
        val cursor = CalendarContract.Reminders.query(contentResolver, eventId, projection)
        return assertNotNull(cursor, "讀不到提示").use { buildList { while (it.moveToNext()) add(it.getInt(0)) } }
    }

    /** 建立行事曆使用的名稱與位址 */
    private companion object {

        /** [replaceWithForeignEvent] 換成的標題 */
        const val FOREIGN_TITLE = "家庭聚餐"

        /** 本機行事曆的帳號，只有測試使用 */
        const val ACCOUNT_NAME = "BuyLedgerInstrumentedTest"

        /** 增減行事曆的位址；系統只接受以同步程式的身分增減行事曆 */
        val calendarsUri: Uri = CalendarContract.Calendars.CONTENT_URI
            .buildUpon()
            .appendQueryParameter(CalendarContract.CALLER_IS_SYNCADAPTER, "true")
            .appendQueryParameter(CalendarContract.Calendars.ACCOUNT_NAME, ACCOUNT_NAME)
            .appendQueryParameter(CalendarContract.Calendars.ACCOUNT_TYPE, CalendarContract.ACCOUNT_TYPE_LOCAL)
            .build()
    }
}

/**
 * 新增提示一定會失敗的行事曆：把一批寫入的最後一個操作換成系統不接受的提示，再交給系統的行事曆
 *
 * 只支援讀取與整批寫入，其他寫入會丟出例外
 *
 * @property systemResolver 存取系統的行事曆資料
 */
internal class FailingReminderProvider(private val systemResolver: ContentResolver) : ContentProvider() {

    /** 收到幾批寫入 */
    var batchCount = 0
        private set

    /**
     * 不需要準備
     *
     * @return 一律是 `true`
     */
    override fun onCreate(): Boolean = true

    /**
     * 讀取系統的行事曆
     *
     * @param uri 要讀取的資料
     * @param projection 要讀取的欄位
     * @param selection 篩選的條件
     * @param selectionArgs 條件裡的值
     * @param sortOrder 排序的方式
     * @return 系統的結果
     */
    override fun query(
        uri: Uri,
        projection: Array<String>?,
        selection: String?,
        selectionArgs: Array<String>?,
        sortOrder: String?,
    ): Cursor? = systemResolver.query(uri, projection, selection, selectionArgs, sortOrder)

    /**
     * 整批寫入系統的行事曆，但最後一個操作換成沒有指定事件的提示
     *
     * @param authority 行事曆的名稱
     * @param operations 整批的操作，最後一個是新增提示
     * @return 不會回傳，因為系統一定不接受
     * @throws IllegalArgumentException 系統不接受提示
     */
    override fun applyBatch(
        authority: String,
        operations: ArrayList<ContentProviderOperation>,
    ): Array<ContentProviderResult> {
        batchCount++
        val invalidReminder = ContentProviderOperation
            .newInsert(CalendarContract.Reminders.CONTENT_URI)
            .withValue(CalendarContract.Reminders.MINUTES, 0)
            .build()
        return systemResolver.applyBatch(authority, ArrayList(operations.dropLast(1) + invalidReminder))
    }

    /**
     * 不支援
     *
     * @param uri 要新增的資料
     * @param values 欄位的值
     * @return 不會回傳
     * @throws UnsupportedOperationException 一律丟出
     */
    override fun insert(uri: Uri, values: ContentValues?): Uri? = throw UnsupportedOperationException()

    /**
     * 不支援
     *
     * @param uri 要更新的資料
     * @param values 欄位的值
     * @param selection 篩選的條件
     * @param selectionArgs 條件裡的值
     * @return 不會回傳
     * @throws UnsupportedOperationException 一律丟出
     */
    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<String>?,
    ): Int = throw UnsupportedOperationException()

    /**
     * 不支援
     *
     * @param uri 要刪除的資料
     * @param selection 篩選的條件
     * @param selectionArgs 條件裡的值
     * @return 不會回傳
     * @throws UnsupportedOperationException 一律丟出
     */
    override fun delete(
        uri: Uri,
        selection: String?,
        selectionArgs: Array<String>?,
    ): Int = throw UnsupportedOperationException()

    /**
     * 不提供資料的種類
     *
     * @param uri 要查詢的資料
     * @return 一律是 `null`
     */
    override fun getType(uri: Uri): String? = null
}

/**
 * 從系統行事曆讀回來的事件
 *
 * @property id 事件的識別碼
 * @property title 標題
 * @property isAllDay 是否是全天事件
 * @property timeZoneId 事件的時區
 * @property startUtcMillis 開始的時間 (Unix 毫秒)
 * @property endUtcMillis 結束的時間 (Unix 毫秒)
 * @property reminderMinutes 每一個提示在事件開始前幾分鐘
 */
internal data class TestCalendarEvent(
    val id: Long,
    val title: String?,
    val isAllDay: Boolean,
    val timeZoneId: String?,
    val startUtcMillis: Long,
    val endUtcMillis: Long,
    val reminderMinutes: List<Int>,
)
