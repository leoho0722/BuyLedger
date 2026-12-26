package com.leoho.buyledger.shared.data

/**
 * 一次帳本查詢的讀取結果
 *
 * @param T 查詢讀到的內容型別
 * @property changeSequence 這次讀取開始之前的變更序號
 * @property content 讀到的內容，或讀取失敗的原因
 */
public class LedgerQueryResult<out T : Any>(
    public val changeSequence: Long,
    public val content: PersistenceResult<T>,
)
