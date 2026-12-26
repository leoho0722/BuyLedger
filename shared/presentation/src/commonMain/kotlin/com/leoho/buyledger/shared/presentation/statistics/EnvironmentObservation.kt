package com.leoho.buyledger.shared.presentation.statistics

import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey

/**
 * 訂閱 App 回到前景與重大時間變更直到 Store 關閉，每個事件回報一次
 *
 * @param I 意圖的型別
 * @param key 訂閱的鍵
 * @param events App 共用的環境事件
 * @param changed 收到事件時要處理的意圖
 * @return 訂閱的副作用
 */
internal fun <I : Any> observeEnvironment(
    key: EffectKey,
    events: AppEnvironmentEventBus,
    changed: I,
): Effect<I> = Effect.Run<I>(key = key, cancelInFlight = false, failureIntent = null) {
    events.events.collect { emit(changed) }
}
