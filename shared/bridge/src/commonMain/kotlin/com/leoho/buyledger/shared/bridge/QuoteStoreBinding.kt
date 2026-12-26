package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.quote.QuoteIntent
import com.leoho.buyledger.shared.presentation.quote.QuoteOutput
import com.leoho.buyledger.shared.presentation.quote.QuoteState
import com.leoho.buyledger.shared.presentation.quote.makeQuoteStore
import org.koin.core.Koin

/**
 * 建立報價的 Store
 *
 * @return 已經開始讀取主檔、匯率與幣別清單的新 Store
 */
internal fun Koin.buildQuoteStore(): Store<QuoteState, QuoteIntent, QuoteOutput> =
    makeQuoteStore(
        runtime = get(),
        lookups = get<LedgerQueries>().lookups,
        exchangeRates = get(),
        currencyCatalog = get(),
        nameCollator = get(),
    )
