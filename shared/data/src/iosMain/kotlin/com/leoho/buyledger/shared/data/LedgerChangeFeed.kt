package com.leoho.buyledger.shared.data

import kotlinx.coroutines.flow.Flow

/**
 * 帳本內容的變更通知，給 Swift 使用
 *
 * @property ledgerChanges 帳本內容的變更序號
 */
public class LedgerChangeFeed internal constructor(private val ledgerChanges: LedgerChanges) {

    /** 收集時先送出目前的序號，之後帳本內容每次改變送出新的序號；來不及接收的中間值會略過 */
    public val changes: Flow<Long> = ledgerChanges.sequence

    /**
     * 目前的序號
     *
     * @return 讀取帳本之前記下它，之後就看得出讀到的內容是否過時
     */
    public fun currentSequence(): Long = ledgerChanges.sequence.value
}

/**
 * 建立 [LedgerChangeFeed]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 持有變更序號的資料庫連線
 * @return [handle] 的變更通知
 */
public fun makeLedgerChangeFeed(handle: DatabaseHandle): LedgerChangeFeed = LedgerChangeFeed(handle.changes)
