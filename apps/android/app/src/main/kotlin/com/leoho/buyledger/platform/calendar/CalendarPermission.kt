package com.leoho.buyledger.platform.calendar

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.activity.result.contract.ActivityResultContract
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import com.leoho.buyledger.platform.ActivityBridge
import com.leoho.buyledger.platform.ActivityResultRequest
import com.leoho.buyledger.platform.ActivityResultType
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** 讀寫系統行事曆的權限 */
internal interface CalendarPermission {

    /**
     * 是否可以讀寫，不詢問使用者；可以在任何執行緒呼叫
     *
     * @return 讀取與寫入都已經允許時為 `true`
     */
    fun isGranted(): Boolean

    /**
     * 詢問使用者
     *
     * @return 詢問之後是否可以讀寫；沒有畫面可以顯示詢問時為目前的狀態
     */
    suspend fun request(): Boolean
}

/**
 * 以系統的權限對話框詢問；使用者不再接受詢問時，系統不顯示對話框並立刻回覆
 *
 * @property context 讀取目前的權限
 * @property activityBridge 開啟系統的對話框
 */
internal class DeviceCalendarPermission(
    private val context: Context,
    private val activityBridge: ActivityBridge,
) : CalendarPermission {

    /** 讓詢問依序進行，系統同一時間只能有一個 */
    private val requestMutex = Mutex()

    /**
     * 是否可以讀寫
     *
     * @return 讀取與寫入都已經允許時為 `true`
     */
    override fun isGranted(): Boolean = calendarPermissions.all {
        ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED
    }

    /**
     * 詢問使用者；等待期間在別處已經允許時不再詢問
     *
     * @return 詢問之後是否可以讀寫
     */
    override suspend fun request(): Boolean = requestMutex.withLock {
        if (!isGranted()) {
            withContext(Dispatchers.Main.immediate) {
                activityBridge.request(ActivityResultRequest(permissionPrompt, input = Unit))
            }
        }
        isGranted()
    }

    /** 詢問權限的對話框 */
    private companion object {

        /** 名稱固定，旋轉之後的結果才接得回來 */
        val permissionPrompt = ActivityResultType(key = "calendarPermission", contract = CalendarPermissionContract())
    }
}

/** 要取得的權限；移除提醒之前要先讀取事件，所以兩個都需要 */
private val calendarPermissions = arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR)

/** 詢問行事曆權限；結果只代表詢問結束，是否允許以系統目前的狀態為準，被中斷的詢問會回傳空的結果 */
private class CalendarPermissionContract : ActivityResultContract<Unit, Unit?>() {

    /** 系統的權限對話框 */
    private val prompt = ActivityResultContracts.RequestMultiplePermissions()

    /**
     * 建立開啟對話框的 intent
     *
     * @param context 目前的 Activity
     * @param input 沒有輸入
     * @return 詢問兩個權限的 intent
     */
    override fun createIntent(context: Context, input: Unit): Intent = prompt.createIntent(context, calendarPermissions)

    /**
     * 詢問已經結束
     *
     * @param resultCode 系統的結果，不使用
     * @param intent 每個權限的結果，不使用
     */
    override fun parseResult(resultCode: Int, intent: Intent?) = Unit
}
