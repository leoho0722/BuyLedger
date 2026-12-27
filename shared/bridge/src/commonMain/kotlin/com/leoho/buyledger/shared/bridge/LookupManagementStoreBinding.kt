package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementOutput
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementState
import com.leoho.buyledger.shared.presentation.lookups.management.makeLookupManagementStore
import org.koin.core.Koin

/**
 * 建立商品類別或對帳狀態管理畫面的 Store
 *
 * @param kind 要管理的主檔種類
 * @return 已經開始讀取帳本的新 Store
 */
internal fun Koin.buildLookupManagementStore(
    kind: LookupManagementKind,
): Store<LookupManagementState, LookupManagementIntent, LookupManagementOutput> =
    makeLookupManagementStore(
        runtime = get(),
        lookups = get<LedgerQueries>().lookups,
        edits = get(),
        kind = kind,
    )
