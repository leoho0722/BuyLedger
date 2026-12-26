package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementOutput
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementState
import com.leoho.buyledger.shared.presentation.lookups.feeitems.makeFeeItemManagementStore
import org.koin.core.Koin

/**
 * 建立費用項目管理畫面的 Store
 *
 * @return 已經開始讀取帳本的新 Store
 */
internal fun Koin.buildFeeItemManagementStore():
    Store<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> =
    makeFeeItemManagementStore(
        runtime = get(),
        lookups = get<LedgerQueries>().lookups,
        edits = get(),
        nameCollator = get(),
    )
