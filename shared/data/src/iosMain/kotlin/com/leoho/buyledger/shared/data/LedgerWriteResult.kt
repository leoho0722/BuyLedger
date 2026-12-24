package com.leoho.buyledger.shared.data

/** 沒有回傳內容的寫入結果，交給平台使用 */
public sealed interface LedgerWriteResult {

    /** 已寫入 */
    public data object Completed : LedgerWriteResult

    /**
     * 失敗；沒有寫入任何資料
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : LedgerWriteResult
}

/**
 * 轉成交給平台的寫入結果
 *
 * @return 成功時是 [LedgerWriteResult.Completed]，失敗時是帶有原因的 [LedgerWriteResult.Failed]
 */
internal fun PersistenceResult<Unit>.toLedgerWriteResult(): LedgerWriteResult = when (this) {
    is PersistenceResult.Success -> LedgerWriteResult.Completed
    is PersistenceResult.Failure -> LedgerWriteResult.Failed(failure.toLedgerFailure())
}
