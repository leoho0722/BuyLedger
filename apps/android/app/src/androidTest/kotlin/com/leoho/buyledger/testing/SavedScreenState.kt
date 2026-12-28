package com.leoho.buyledger.testing

import android.app.Activity
import android.app.Application
import android.os.Bundle

/**
 * 在系統把畫面狀態交給新的 Activity 之前，讀取或修改它
 *
 * 拆除畫面時 Compose 會再改一次保存的內容，所以等原本的 Activity 銷毀之後才執行
 *
 * @receiver 即將重建的 Activity
 * @param action 使用保存的畫面狀態
 */
internal fun Activity.useSavedState(action: (Bundle) -> Unit) {
    var savedState: Bundle? = null
    val observer = object : Application.ActivityLifecycleCallbacks {
        override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) = Unit
        override fun onActivityStarted(activity: Activity) = Unit
        override fun onActivityResumed(activity: Activity) = Unit
        override fun onActivityPaused(activity: Activity) = Unit
        override fun onActivityStopped(activity: Activity) = Unit
        override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit
        override fun onActivityDestroyed(activity: Activity) = Unit

        override fun onActivityPostSaveInstanceState(activity: Activity, outState: Bundle) {
            savedState = outState
        }

        override fun onActivityPostDestroyed(activity: Activity) {
            savedState?.let(action)
        }
    }
    registerActivityLifecycleCallbacks(observer)
}
