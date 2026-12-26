package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LedgerOrder

/** 訂單查詢讀取訂單的方式；故障注入以替身取代它 */
public fun interface OrdersQueryLoader {

    /**
     * 讀取全部訂單
     *
     * @return 訂單，或讀取失敗的原因
     */
    public suspend fun load(): PersistenceResult<List<LedgerOrder>>
}
