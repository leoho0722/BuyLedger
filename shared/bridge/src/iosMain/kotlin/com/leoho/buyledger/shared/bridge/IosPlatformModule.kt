package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.NativeDriverFactory
import com.leoho.buyledger.shared.data.WriteBackPolicy
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.makeStoreRuntime
import org.koin.core.module.Module
import org.koin.dsl.module

/**
 * iOS 自己的綁定，全域容器與測試環境共用
 *
 * @param writeBackPolicy 帳本的寫入是否要寫回 SwiftData
 * @param bindings 由 App 實作的平台功能
 * @return 註冊 [writeBackPolicy]、[NameCollator]、[DriverFactory]、[StoreFaultReporter] 與 [StoreRuntime] 單例的模組
 */
internal fun iosPlatformModule(writeBackPolicy: WriteBackPolicy, bindings: IosPlatformBindings): Module = module {
    single { writeBackPolicy }
    single<NameCollator> { LocalizedStandardNameCollator() }
    single<DriverFactory> { NativeDriverFactory() }
    single<StoreFaultReporter> { bindings.storeFaultReporter }
    // 建立容器時就建立，主執行緒派送器不符合要求時在啟動時失敗，而不是開第一個畫面時
    single<StoreRuntime>(createdAtStart = true) { makeStoreRuntime(faultReporter = get()) }
}
