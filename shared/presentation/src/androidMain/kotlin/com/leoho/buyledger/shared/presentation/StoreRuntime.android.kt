package com.leoho.buyledger.shared.presentation

import android.os.Looper
import com.leoho.buyledger.shared.data.LedgerAssemblyApi
import kotlinx.coroutines.Dispatchers

/**
 * 建立 Android 的 [StoreRuntime]
 *
 * @param faultReporter 由 App 實作的錯誤回報
 * @return 在主執行緒處理意圖、在背景執行緒計算的執行環境
 */
@LedgerAssemblyApi
public fun makeStoreRuntime(faultReporter: StoreFaultReporter): StoreRuntime = StoreRuntime(
    // `Dispatchers.Main.immediate` 在主執行緒會直接執行，不符合 `StoreRuntime` 的要求
    mainDispatcher = Dispatchers.Main,
    computeDispatcher = Dispatchers.Default,
    isMainThread = { Looper.getMainLooper().isCurrentThread },
    faultReporter = faultReporter,
)
