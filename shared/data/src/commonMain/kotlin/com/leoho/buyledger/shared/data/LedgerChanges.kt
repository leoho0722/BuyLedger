package com.leoho.buyledger.shared.data

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

/**
 * 帳本內容的變更序號：只增加，不說明改了什麼
 *
 * 帳本寫入、資料庫開啟或關閉，以及整份匯入或清空之後各加一。遷移狀態與幣別快取的寫入不加，
 * 因為它們不改變帳本的內容
 */
public class LedgerChanges internal constructor() {

    /** [sequence] 的儲存位置 */
    private val mutableSequence = MutableStateFlow(0L)

    /** 目前的序號；讀取帳本之前先記下它，之後才判斷得出讀到的內容是否過時 */
    public val sequence: StateFlow<Long> = mutableSequence.asStateFlow()

    /** 帳本內容改變之後呼叫，序號加一 */
    internal fun advance() {
        mutableSequence.update { it + 1 }
    }
}
