package com.leoho.buyledger.platform

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import androidx.lifecycle.Lifecycle
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvent
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventEmitter
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEvents
import java.time.ZoneId
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.merge

/**
 * 回到前景、跨日、校時與更改時區時，通知共用模組重新計算
 *
 * @property timeZone 裝置目前的時區，和 [DeviceCalendarSource] 使用同一個，收到通知時讀到的才是新的時區
 * @property foregroundReturns 每次從背景回到前景，見 [returnsToForeground]
 * @property clockChanges 每次跨日或校時，見 [clockChanges]
 */
class DeviceEnvironmentEvents(
    private val timeZone: StateFlow<ZoneId>,
    private val foregroundReturns: Flow<Unit>,
    private val clockChanges: Flow<Unit>,
) : AppEnvironmentEvents {

    /**
     * 送出事件，直到被取消
     *
     * @param emitter 接收事件的物件
     */
    override suspend fun observe(emitter: AppEnvironmentEventEmitter) {
        merge(
            foregroundReturns.map { AppEnvironmentEvent.FOREGROUND },
            clockChanges.map { AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE },
            // 第一個值是開始收聽時的時區，不是更改
            timeZone.drop(1).map { AppEnvironmentEvent.SIGNIFICANT_TIME_CHANGE },
        ).collect(emitter::emit)
    }
}

/**
 * 找出從背景回到前景的時候；開啟 App 時的第一次進入前景不算，畫面出現時就會讀取
 *
 * @receiver 整個行程的生命週期事件
 * @return 每次回到前景送出一個
 */
internal fun Flow<Lifecycle.Event>.returnsToForeground(): Flow<Unit> = flow {
    var isInBackground = false
    collect { event ->
        when (event) {
            Lifecycle.Event.ON_STOP -> isInBackground = true

            Lifecycle.Event.ON_START -> if (isInBackground) {
                isInBackground = false
                emit(Unit)
            }

            else -> Unit
        }
    }
}

/**
 * 系統的日期或時間改變；時區由 [DeviceTimeZone] 處理，這裡不收，否則可能在它更新之前送出
 *
 * @receiver application context
 * @return 每次跨日或校時送出一個，不再收集時取消登記
 */
internal fun Context.clockChanges(): Flow<Unit> = callbackFlow {
    val receiver = object : BroadcastReceiver() {

        /**
         * 轉送一次改變
         *
         * @param receiverContext 登記時使用的 context
         * @param intent 系統的通知
         */
        override fun onReceive(receiverContext: Context, intent: Intent) {
            trySend(Unit)
        }
    }
    val filter = IntentFilter(Intent.ACTION_TIME_CHANGED).apply { addAction(Intent.ACTION_DATE_CHANGED) }
    // 只有系統能送出這些廣播，所以不指定要不要開放給其他 App
    registerReceiver(receiver, filter)
    awaitClose { unregisterReceiver(receiver) }
}
