@file:OptIn(LedgerAssemblyApi::class)

package com.leoho.buyledger.ui.navigation

import android.os.Looper
import com.leoho.buyledger.shared.data.LedgerAssemblyApi
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlinx.coroutines.Dispatchers

/**
 * 計算 `Store.close()` 呼叫次數的執行環境，用來發現重複關閉
 *
 * 重複關閉沒有可以觀察的結果，副作用也只取消一次；Store 每次關閉前都會確認目前的執行緒，所以在那裡計算
 */
class CloseCountingRuntime {

    /** 全部的 Store 被要求關閉的次數；只在主執行緒讀取 */
    var closeCallCount = 0
        private set

    /** 測試畫面的 Store 使用的執行環境 */
    val storeRuntime = StoreRuntime(
        mainDispatcher = Dispatchers.Main,
        computeDispatcher = Dispatchers.Default,
        isMainThread = ::checkMainThread,
        faultReporter = object : StoreFaultReporter {
            override fun report(kind: StoreFaultKind, detail: String) = Unit
        },
    )

    /**
     * 確認目前的執行緒，由 `Store.close()` 呼叫時加一次
     *
     * @return 在主執行緒時為 `true`
     */
    private fun checkMainThread(): Boolean {
        val isMainThread = Looper.getMainLooper().isCurrentThread
        val isClosing = Thread.currentThread().stackTrace.any {
            it.className == Store::class.java.name && it.methodName == "close"
        }
        if (isMainThread && isClosing) closeCallCount += 1
        return isMainThread
    }
}
