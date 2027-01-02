package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.fx.FXIntent
import com.leoho.buyledger.shared.presentation.fx.FXOutput
import com.leoho.buyledger.shared.presentation.fx.FXState
import com.leoho.buyledger.shared.presentation.fx.makeFXStore
import org.koin.core.Koin

/**
 * 建立匯率頁的 Store
 *
 * @return 已經開始讀取匯率與幣別清單的新 Store
 */
internal fun Koin.buildFXStore(): Store<FXState, FXIntent, FXOutput> = makeFXStore(
    runtime = get(),
    exchangeRates = get(),
    currencyCatalog = get(),
    nameCollator = get(),
)
