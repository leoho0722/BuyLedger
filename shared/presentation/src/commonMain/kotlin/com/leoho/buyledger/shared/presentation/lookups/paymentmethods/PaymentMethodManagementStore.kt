package com.leoho.buyledger.shared.presentation.lookups.paymentmethods

import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime

/**
 * 建立付款方式管理畫面的 Store 並立刻開始讀取主檔；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param lookups 全部主檔的查詢
 * @param edits 主檔的讀寫
 * @return 已經開始讀取的新 Store，用完要呼叫 [Store.close]
 */
public fun makePaymentMethodManagementStore(
    runtime: StoreRuntime,
    lookups: LedgerQuerySource<LookupCatalogReadResult>,
    edits: LookupEdits,
): Store<PaymentMethodManagementState, PaymentMethodManagementIntent, PaymentMethodManagementOutput> =
    Store(PaymentMethodManagementReducer(lookups, edits), runtime).also { it.send(Started) }
