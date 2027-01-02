package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime

/**
 * 建立訂單來源管理畫面的 Store 並立刻開始讀取主檔，不等畫面出現；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param lookups 全部主檔的查詢
 * @param edits 主檔的寫入與單次讀取
 * @param nameCollator 名稱的排序規則
 * @return 已經開始讀取的新 Store，用完要呼叫 [Store.close]
 */
public fun makeOrderSourceManagementStore(
    runtime: StoreRuntime,
    lookups: LedgerQuerySource<LookupCatalogReadResult>,
    edits: LookupEdits,
    nameCollator: NameCollator,
): Store<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> =
    Store(OrderSourceManagementReducer(lookups, edits, nameCollator), runtime).also { it.send(Started) }
