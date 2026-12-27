package com.leoho.buyledger.platform.biometrics

import androidx.lifecycle.ViewModel
import kotlinx.coroutines.sync.Mutex

/**
 * 讓系統的驗證一次只進行一個
 *
 * [androidx.biometric.BiometricPrompt] 在同一個 Activity 只留最後一個 callback，上一次驗證結束之前就開始下一次時，
 * 上一次的取消會送到下一次，而且新的驗證畫面不會顯示
 */
internal class PromptTurns {

    /** 目前的驗證持有的鎖，先來的先取得 */
    private val mutex = Mutex()

    /**
     * 等上一次的驗證結束後執行；[block] 被取消時立刻返回，不等系統的驗證畫面收起
     *
     * @param R 結果的型別
     * @param block 顯示驗證畫面並等待結果，要以 [PromptTurn] 告知驗證的開始與結束
     * @return [block] 的結果
     * @throws kotlinx.coroutines.CancellationException 等待或執行期間呼叫端被取消時
     */
    suspend fun <R> withTurn(block: suspend (PromptTurn) -> R): R {
        mutex.lock()
        val turn = PromptTurn(onEnd = { mutex.unlock() })
        return try {
            block(turn)
        } finally {
            turn.requestFinished()
        }
    }
}

/**
 * 一次驗證的期間：呼叫端不再等待，而且系統的驗證也結束之後，才輪到下一個
 *
 * 函式都在主執行緒呼叫
 *
 * @property onEnd 輪到下一個時執行，只有一次
 */
internal class PromptTurn(private val onEnd: () -> Unit) {

    /** 系統的驗證是否已經開始而且還沒結束 */
    private var isPromptActive = false

    /** 呼叫端是否已經不再等待 */
    private var isRequestFinished = false

    /** 是否已經輪到下一個 */
    private var hasEnded = false

    /** 系統的驗證已經開始 */
    fun promptStarted() {
        isPromptActive = true
    }

    /** 系統的驗證已經結束，之後不會再有結果；重複呼叫時不做事 */
    fun promptEnded() {
        isPromptActive = false
        endIfPossible()
    }

    /** 呼叫端已經有結果或被取消 */
    fun requestFinished() {
        isRequestFinished = true
        endIfPossible()
    }

    /** 兩件事都完成時輪到下一個 */
    private fun endIfPossible() {
        if (isPromptActive || !isRequestFinished || hasEnded) return
        hasEnded = true
        onEnd()
    }
}

/** 在 Activity 真正結束時結束它的驗證：那時系統不會再回報結果；旋轉後的 Activity 使用同一個 */
internal class PromptLifetime : ViewModel() {

    /** 這個 Activity 最近一次的驗證；沒有驗證過時為 `null` */
    var turn: PromptTurn? = null

    /** 結束還沒有結果的驗證 */
    override fun onCleared() {
        turn?.promptEnded()
    }
}
