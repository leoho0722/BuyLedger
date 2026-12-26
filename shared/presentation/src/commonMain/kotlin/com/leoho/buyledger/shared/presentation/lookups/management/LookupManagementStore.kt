package com.leoho.buyledger.shared.presentation.lookups.management

import com.leoho.buyledger.shared.data.LedgerManagedLookupKind
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime

/**
 * 建立類別或對帳狀態管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param lookups 全部主檔的查詢
 * @param edits 主檔的寫入
 * @param kind 畫面管理的主檔種類
 * @return 已經開始讀取的新 Store，用完要呼叫 [Store.close]
 */
public fun makeLookupManagementStore(
    runtime: StoreRuntime,
    lookups: LedgerQuerySource<LookupCatalogReadResult>,
    edits: LookupEdits,
    kind: LedgerManagedLookupKind,
): Store<LookupManagementState, LookupManagementIntent, LookupManagementOutput> =
    Store(LookupManagementReducer(lookups, edits, kind), runtime).also { it.send(Started) }
