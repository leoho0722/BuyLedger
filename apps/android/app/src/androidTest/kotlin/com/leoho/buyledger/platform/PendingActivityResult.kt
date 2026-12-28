package com.leoho.buyledger.platform

import android.app.Instrumentation
import android.os.Bundle
import androidx.activity.ComponentActivity

/**
 * 把結果送回最近一次開啟、還在等結果的要求，和系統一樣經由 Activity 的 registry；在主執行緒呼叫
 *
 * registry 沒有公開正在等待的要求，所以從它保存的狀態讀取；鍵名不是公開的 API，升級 androidx.activity 時可能改變
 *
 * @receiver 目前的 Activity，可以是重建之後的
 * @param result 使用者在開啟的畫面選擇的結果
 * @throws IllegalStateException 保存的狀態裡找不到需要的鍵時
 * @throws NoSuchElementException 沒有正在等待的要求時
 */
internal fun ComponentActivity.finishPendingRequest(result: Instrumentation.ActivityResult) {
    val state = Bundle().also(activityResultRegistry::onSaveInstanceState)
    // 沒有等待中的要求時清單是空的，鍵仍然在；先讀完三個鍵，才分得出是格式改了還是沒有要求
    val launchedKeys = requireSaved("KEY_COMPONENT_ACTIVITY_LAUNCHED_KEYS", state::getStringArrayList)
    val registeredKeys = requireSaved("KEY_COMPONENT_ACTIVITY_REGISTERED_KEYS", state::getStringArrayList)
    val requestCodes = requireSaved("KEY_COMPONENT_ACTIVITY_REGISTERED_RCS", state::getIntegerArrayList)
    val requestCode = requestCodes[registeredKeys.indexOf(launchedKeys.last())]
    activityResultRegistry.dispatchResult(requestCode, result.resultCode, result.resultData)
}

/**
 * 讀取 registry 保存的一份清單
 *
 * @param T 清單的內容
 * @param key 保存時使用的鍵
 * @param read 以鍵讀取清單；沒有這個鍵或型別不同時是 `null`
 * @return 保存的清單
 * @throws IllegalStateException 讀不到清單時
 */
private fun <T> requireSaved(key: String, read: (String) -> List<T>?): List<T> = checkNotNull(read(key)) {
    "androidx.activity 保存等待中要求的格式改了，找不到 $key；請依新的格式修改 finishPendingRequest"
}
