package com.leoho.buyledger.shared.data

import kotlinx.coroutines.flow.Flow

/**
 * 訂閱一種帳本查詢的介面
 *
 * @param T 查詢讀到的內容型別
 */
public interface LedgerQuerySource<out T : Any> {

    /** 讀取結果；有訂閱者時讀取，帳本內容改變之後重新讀取 */
    public val results: Flow<LedgerQueryResult<T>>

    /** 重新讀取一次，給使用者按重試時使用 */
    public fun reload()

    /** 最近一次讀取沒有完整成功時再讀一次；回到前景時使用，已經讀到完整內容時不讀取 */
    public fun reloadAfterFailure()
}
