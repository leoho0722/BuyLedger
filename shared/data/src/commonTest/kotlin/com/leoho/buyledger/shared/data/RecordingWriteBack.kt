package com.leoho.buyledger.shared.data

/**
 * 記下每一次呼叫的寫回掛勾
 *
 * @property onFinish [finishWrite] 記下結果之後執行
 */
internal class RecordingWriteBack(private val onFinish: () -> Unit = {}) : LegacyWriteBack {

    /** 已經發出的序號，依順序 */
    val begunSequences = mutableListOf<Long>()

    /** 已經結束的寫入，依順序 */
    val finishedWrites = mutableListOf<FinishedWrite>()

    /**
     * 發出下一個序號
     *
     * @return 從 1 開始的序號
     */
    override fun beginWrite(): Long = (begunSequences.size + 1L).also(begunSequences::add)

    /**
     * 記下一筆寫入的結果
     *
     * @param sequence 這一筆的序號
     * @param operation 要重做的寫入
     * @param resultCode 寫入的結果
     */
    override fun finishWrite(sequence: Long, operation: WriteBackOperation?, resultCode: WriteResultCode) {
        finishedWrites += FinishedWrite(sequence, operation, resultCode)
        onFinish()
    }

    /**
     * 一筆結束的寫入
     *
     * @property sequence 這一筆的序號
     * @property operation 要重做的寫入
     * @property resultCode 寫入的結果
     */
    data class FinishedWrite(
        val sequence: Long,
        val operation: WriteBackOperation?,
        val resultCode: WriteResultCode,
    )
}
