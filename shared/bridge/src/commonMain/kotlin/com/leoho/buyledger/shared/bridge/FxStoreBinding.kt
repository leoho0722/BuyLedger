package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.fx.FxIntent
import com.leoho.buyledger.shared.presentation.fx.FxOutput
import com.leoho.buyledger.shared.presentation.fx.FxState
import com.leoho.buyledger.shared.presentation.fx.makeFxStore
import org.koin.core.Koin

/**
 * 建立匯率頁的 Store
 *
 * @return 已經開始讀取匯率與幣別清單的新 Store
 */
internal fun Koin.buildFxStore(): Store<FxState, FxIntent, FxOutput> =
    makeFxStore(
        runtime = get(),
        exchangeRates = get(),
        currencyCatalog = get(),
        nameCollator = get(),
    )
