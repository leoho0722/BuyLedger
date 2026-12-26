package com.leoho.buyledger.shared.data

/**
 * 記下每一次呼叫的寫回掛勾
 *
 * @property onBegin [beginWrite] 發出序號之後執行，參數是這個序號
 * @property onFinish [finishWrite] 記下結果之後執行，參數是這一筆的序號
 */
internal class RecordingWriteBack(
    private val onBegin: (Long) -> Unit = {},
    private val onFinish: (Long) -> Unit = {},
) : LegacyWriteBack {

    /** 已經發出的序號，依順序 */
    val begunSequences = mutableListOf<Long>()

    /** 已經結束的寫入，依順序 */
    val finishedWrites = mutableListOf<FinishedWrite>()

    /**
     * 發出下一個序號
     *
     * @return 從 1 開始的序號
     */
    override fun beginWrite(): Long {
        val sequence = begunSequences.size + 1L
        begunSequences += sequence
        onBegin(sequence)
        return sequence
    }

    /**
     * 記下一筆寫入的結果
     *
     * @param sequence 這一筆的序號
     * @param operation 要重做的寫入
     * @param resultCode 寫入的結果
     */
    override fun finishWrite(sequence: Long, operation: WriteBackOperation?, resultCode: WriteResultCode) {
        finishedWrites += FinishedWrite(sequence, operation, resultCode)
        onFinish(sequence)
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
