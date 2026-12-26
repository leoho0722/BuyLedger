package com.leoho.buyledger.shared.presentation

import com.leoho.buyledger.shared.data.LedgerQueryResult
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import kotlin.test.assertTrue
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableSharedFlow

/**
 * 由測試送出讀取結果的查詢來源，不需要資料庫
 *
 * 和正式的查詢一樣，訂閱時先收到最後一次的結果
 *
 * @param T 查詢讀到的內容型別
 */
internal class FakeLedgerQuerySource<T : Any> : LedgerQuerySource<T> {

    /** 送出的結果；緩衝讓訂閱端還沒處理完時也能再送 */
    private val mutableResults = MutableSharedFlow<LedgerQueryResult<T>>(replay = 1, extraBufferCapacity = 16)

    /** 沒有指定序號時，下一個結果的變更序號：最近一次送出的序號加一 */
    var nextSequence = 0L
        private set

    /** 測試送出的讀取結果 */
    override val results: Flow<LedgerQueryResult<T>> = mutableResults

    /** [reload] 被呼叫的次數 */
    var reloadCount = 0
        private set

    /** 目前的訂閱者數 */
    val subscriberCount: Int
        get() = mutableResults.subscriptionCount.value

    /** 只記下次數，結果由測試另外送出 */
    override fun reload() {
        reloadCount += 1
    }

    /** 不補讀：由 `AppSessionStore` 的測試以傳入的函式驗證 */
    override fun reloadAfterFailure() = Unit

    /**
     * 送出一次讀取成功的結果
     *
     * @param content 讀到的內容
     * @param changeSequence 結果帶的變更序號
     */
    fun succeed(content: T, changeSequence: Long = nextSequence) {
        publish(changeSequence, PersistenceResult.Success(content))
    }

    /**
     * 送出一次讀取失敗的結果
     *
     * @param failure 失敗的原因
     * @param changeSequence 結果帶的變更序號
     */
    fun fail(
        failure: PersistenceFailure = PersistenceFailure.DatabaseUnavailable,
        changeSequence: Long = nextSequence,
    ) {
        publish(changeSequence, PersistenceResult.Failure(failure))
    }

    /**
     * 送出一個結果
     *
     * @param changeSequence 結果帶的變更序號
     * @param content 內容或失敗原因
     * @throws AssertionError 緩衝滿了、結果送不出去時
     */
    private fun publish(changeSequence: Long, content: PersistenceResult<T>) {
        nextSequence = changeSequence + 1
        assertTrue(mutableResults.tryEmit(LedgerQueryResult(changeSequence, content)), "結果送不出去")
    }
}
