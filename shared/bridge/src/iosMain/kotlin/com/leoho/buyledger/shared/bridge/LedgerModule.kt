package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.CampaignLedger
import com.leoho.buyledger.shared.data.CurrencyLedger
import com.leoho.buyledger.shared.data.LedgerInspector
import com.leoho.buyledger.shared.data.LookupLedger
import com.leoho.buyledger.shared.data.OrderLedger
import com.leoho.buyledger.shared.data.makeCampaignLedger
import com.leoho.buyledger.shared.data.makeCurrencyLedger
import com.leoho.buyledger.shared.data.makeLedgerInspector
import com.leoho.buyledger.shared.data.makeLookupLedger
import com.leoho.buyledger.shared.data.makeOrderLedger
import org.koin.core.module.Module
import org.koin.dsl.module

/**
 * 以原始值讀寫帳本的入口，只有 iOS 的 Swift 程式使用
 *
 * @return 註冊 [OrderLedger]、[CampaignLedger]、[LookupLedger]、[CurrencyLedger] 與 [LedgerInspector] 單例的模組
 */
internal fun ledgerModule(): Module = module {
    single<OrderLedger> { makeOrderLedger(repository = get(), location = get()) }
    single<CampaignLedger> { makeCampaignLedger(repository = get()) }
    single<LookupLedger> { makeLookupLedger(repository = get()) }
    single<CurrencyLedger> { makeCurrencyLedger(handle = get()) }
    single<LedgerInspector> { makeLedgerInspector(handle = get(), orders = get(), location = get()) }
}
