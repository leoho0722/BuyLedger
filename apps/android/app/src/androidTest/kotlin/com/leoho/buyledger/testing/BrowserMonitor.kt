package com.leoho.buyledger.testing

import android.app.Activity
import android.app.Instrumentation
import android.content.ActivityNotFoundException
import android.content.Intent
import androidx.test.platform.app.InstrumentationRegistry
import java.util.concurrent.CopyOnWriteArrayList

/**
 * 攔下用瀏覽器開啟網頁的要求並記錄網址，畫面留在 App
 *
 * @property isBrowserInstalled 裝置有沒有瀏覽器；沒有時開啟網頁會失敗
 */
internal class BrowserMonitor(private val isBrowserInstalled: Boolean) : Instrumentation.ActivityMonitor() {

    /** 依序要求開啟的網址 */
    val addresses = CopyOnWriteArrayList<String>()

    /**
     * 只攔下開啟網頁的要求
     *
     * @param intent App 要開啟的畫面
     * @return 攔下時的結果；其他畫面照常開啟時為 `null`
     * @throws ActivityNotFoundException 裝置沒有瀏覽器時
     */
    override fun onStartActivity(intent: Intent): Instrumentation.ActivityResult? {
        if (intent.action != Intent.ACTION_VIEW || intent.scheme != "https") return null
        addresses += intent.dataString.orEmpty()
        if (!isBrowserInstalled) throw ActivityNotFoundException()
        return Instrumentation.ActivityResult(Activity.RESULT_CANCELED, null)
    }
}

/**
 * 執行期間攔下開啟網頁的要求
 *
 * @param isBrowserInstalled 裝置有沒有瀏覽器
 * @param block 會開啟網頁的操作
 * @return 依序要求開啟的網址
 */
internal fun openedAddresses(isBrowserInstalled: Boolean = true, block: () -> Unit): List<String> {
    val instrumentation = InstrumentationRegistry.getInstrumentation()
    val monitor = BrowserMonitor(isBrowserInstalled)
    instrumentation.addMonitor(monitor)
    try {
        block()
        instrumentation.waitForIdleSync()
    } finally {
        instrumentation.removeMonitor(monitor)
    }
    return monitor.addresses.toList()
}
