package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.launch

/**
 * 訂閱一次平台的環境事件，再分給每個收集者
 *
 * 建立時立刻訂閱。平台返回或丟出錯誤後不重新訂閱，避免立刻返回的實作讓它不停重試；
 * 收集者繼續等待，只是收不到新事件
 *
 * @param source 平台的環境事件
 * @param scope 訂閱執行的範圍，存活時間和 App 相同
 */
public class AppEnvironmentEventBus(source: AppEnvironmentEvents, scope: CoroutineScope) {

    /** 轉送事件的串流 */
    private val mutableEvents = MutableSharedFlow<AppEnvironmentEvent>()

    /** 開始收集之後發生的事件，不重播先前的事件 */
    public val events: SharedFlow<AppEnvironmentEvent> = mutableEvents.asSharedFlow()

    init {
        scope.launch { source.environmentEvents().collect(mutableEvents) }
    }
}
