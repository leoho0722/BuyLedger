package com.leoho.buyledger.shared.presentation

import com.leoho.buyledger.shared.data.LedgerAssemblyApi
import kotlinx.coroutines.Dispatchers
import platform.Foundation.NSThread

/**
 * 建立 iOS 的 [StoreRuntime]
 *
 * @param faultReporter 由 App 實作的錯誤回報
 * @return 在主佇列處理意圖、在背景執行緒計算的執行環境
 */
@LedgerAssemblyApi
public fun makeStoreRuntime(faultReporter: StoreFaultReporter): StoreRuntime = StoreRuntime(
    mainDispatcher = Dispatchers.Main,
    computeDispatcher = Dispatchers.Default,
    isMainThread = { NSThread.isMainThread },
    faultReporter = faultReporter,
)
