package com.leoho.buyledger.platform

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import java.time.ZoneId
import java.util.TimeZone
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * 裝置目前的時區；畫面顯示日期、共用模組分日分月與時間變更的事件都讀同一個 [zone]
 *
 * 整個行程只建立一個，收聽到行程結束，所以不取消登記
 *
 * @param context application context
 */
class DeviceTimeZone(context: Context) {

    /** [zone] 的儲存位置 */
    private val mutableZone = MutableStateFlow(ZoneId.systemDefault())

    /** 目前的時區，系統更改時區時更新；行程在背景被系統快取時，回到前景才收到更改 */
    val zone: StateFlow<ZoneId> = mutableZone.asStateFlow()

    /** 系統更改時區時更新 [zone] */
    private val receiver = object : BroadcastReceiver() {

        /**
         * 改用新的時區
         *
         * @param receiverContext 登記時使用的 context
         * @param intent 系統的通知
         */
        override fun onReceive(receiverContext: Context, intent: Intent) {
            // 不讀行程的預設時區：系統另外通知行程更新它，不保證在這個廣播之前完成
            val timeZoneId = intent.getStringExtra(Intent.EXTRA_TIMEZONE) ?: return
            mutableZone.value = TimeZone.getTimeZone(timeZoneId).toZoneId()
        }
    }

    init {
        // 只有系統能送出這個廣播，所以不指定要不要開放給其他 App
        context.registerReceiver(receiver, IntentFilter(Intent.ACTION_TIMEZONE_CHANGED))
        // 登記之後再讀一次，建立期間的更改才不會漏掉
        mutableZone.value = ZoneId.systemDefault()
    }
}
