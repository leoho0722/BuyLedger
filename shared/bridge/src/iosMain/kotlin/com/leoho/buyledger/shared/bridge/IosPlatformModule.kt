package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.NativeDriverFactory
import org.koin.core.module.Module
import org.koin.dsl.module

/**
 * iOS 自己的綁定，全域容器與測試環境共用
 *
 * @return 註冊 [NameCollator] 與 [DriverFactory] 單例的模組
 */
internal fun iosPlatformModule(): Module = module {
    single<NameCollator> { LocalizedStandardNameCollator() }
    single<DriverFactory> { NativeDriverFactory() }
}
