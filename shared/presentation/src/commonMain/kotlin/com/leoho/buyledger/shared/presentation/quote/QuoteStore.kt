package com.leoho.buyledger.shared.presentation.quote

import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime

/**
 * 建立報價頁的 Store 並立刻開始讀取主檔、匯率與幣別清單，不等畫面出現；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param lookups 全部主檔的查詢
 * @param exchangeRates 匯率的來源
 * @param currencyCatalog 快取的幣別清單
 * @param nameCollator 名稱與幣別代碼的排序規則
 * @return 已經開始讀取的新 Store，用完要呼叫 [Store.close]
 */
public fun makeQuoteStore(
    runtime: StoreRuntime,
    lookups: LedgerQuerySource<LookupCatalogReadResult>,
    exchangeRates: ExchangeRateProvider,
    currencyCatalog: CurrencyCatalogProvider,
    nameCollator: NameCollator,
): Store<QuoteState, QuoteIntent, QuoteOutput> =
    Store(QuoteReducer(lookups, exchangeRates, currencyCatalog, nameCollator), runtime).also { it.send(Started) }
