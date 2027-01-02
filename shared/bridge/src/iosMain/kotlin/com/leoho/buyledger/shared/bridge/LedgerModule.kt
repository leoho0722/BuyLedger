package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.CurrencyCache
import com.leoho.buyledger.shared.data.makeCurrencyCache
import org.koin.core.module.Module
import org.koin.dsl.module

/**
 * 幣別快取的入口，只有 iOS 的 Swift 程式使用
 *
 * @return 註冊 [CurrencyCache] 單例的模組
 */
internal fun ledgerModule(): Module = module {
    single<CurrencyCache> { makeCurrencyCache(handle = get()) }
}
