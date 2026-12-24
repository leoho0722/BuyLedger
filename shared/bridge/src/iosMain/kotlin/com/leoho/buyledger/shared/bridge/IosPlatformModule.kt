package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.NativeDriverFactory
import com.leoho.buyledger.shared.data.WriteBackPolicy
import org.koin.core.module.Module
import org.koin.dsl.module

/**
 * iOS 自己的綁定，全域容器與測試環境共用
 *
 * @param writeBackPolicy 帳本的寫入是否要寫回 SwiftData
 * @return 註冊 [writeBackPolicy]、[NameCollator] 與 [DriverFactory] 單例的模組
 */
internal fun iosPlatformModule(writeBackPolicy: WriteBackPolicy): Module = module {
    single { writeBackPolicy }
    single<NameCollator> { LocalizedStandardNameCollator() }
    single<DriverFactory> { NativeDriverFactory() }
}
