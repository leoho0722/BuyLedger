package com.leoho.buyledger.shared.data

import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * 帳本寫入的唯一入口：依到達的順序一次提交一筆，寫入之後讓變更序號前進
 *
 * 開始等待之後不受取消影響：寫入照常完成，呼叫端收到真正的結果
 *
 * @property changes 寫入之後要加一的變更序號
 * @param dispatcher 執行提交的執行緒，不可以是主執行緒
 */
public class LedgerWriter internal constructor(private val changes: LedgerChanges, dispatcher: CoroutineDispatcher) {

    /** 一次只執行一件工作的執行緒，讓呼叫依到達的順序排隊 */
    private val serialDispatcher = dispatcher.limitedParallelism(1)

    /** 提交使用的鎖；和 [DatabaseHandle] 的鎖同時持有時，一定先取得這一個 */
    private val mutex = Mutex()

    /**
     * 提交一筆寫入
     *
     * @param T 寫入的回傳值型別
     * @param commit 執行一個交易，回傳交易的結果
     * @return [commit] 的結果；它丟出例外 (包含取消) 時是 [PersistenceFailure.SaveFailed]
     */
    internal suspend fun <T> write(commit: suspend () -> PersistenceResult<LedgerCommit<T>>): PersistenceResult<T> =
        inOrder {
            val result = try {
                commit()
            } catch (error: Throwable) {
                PersistenceResult.Failure(PersistenceFailure.SaveFailed(error))
            }
            when (result) {
                is PersistenceResult.Success -> {
                    if (result.value.didWrite) changes.advance()
                    PersistenceResult.Success(result.value.value)
                }

                is PersistenceResult.Failure -> result
            }
        }

    /**
     * 等先前送出的寫入結束後讀取，讀到的內容一定包含它們
     *
     * 不推進變更序號；等待途中可以取消
     *
     * @param T 讀到的內容型別
     * @param block 執行一次讀取
     * @return [block] 的回傳值
     */
    internal suspend fun <T> readAfterWrites(block: suspend () -> T): T =
        withContext(serialDispatcher) { mutex.withLock { block() } }

    /**
     * 依到達的順序執行 [block]，一次一件，不受取消影響
     *
     * 兩層 `withContext` 不可以合併，切換執行緒的那一層在呼叫端已取消時會丟掉結果
     *
     * @param T [block] 回傳值的型別
     * @param block 持有鎖時執行的工作
     * @return [block] 的回傳值
     */
    private suspend fun <T> inOrder(block: suspend () -> T): T = withContext(NonCancellable) {
        withContext(serialDispatcher) { mutex.withLock { block() } }
    }
}

/**
 * 一個交易的結果
 *
 * @param T 回傳值的型別
 * @property value 交給呼叫端的回傳值
 * @property didWrite 是否真的寫入；`true` 時變更序號前進，訂閱的查詢會重新讀取
 */
internal class LedgerCommit<out T> private constructor(val value: T, val didWrite: Boolean) {

    /** 建立兩種結果的函式 */
    companion object {

        /**
         * 已經寫入
         *
         * @param T 回傳值的型別
         * @param value 交給呼叫端的回傳值
         * @return 已寫入的結果
         */
        fun <T> written(value: T): LedgerCommit<T> = LedgerCommit(value, didWrite = true)

        /**
         * 沒有改變任何資料，例如被業務規則拒絕
         *
         * @param T 回傳值的型別
         * @param value 交給呼叫端的回傳值
         * @return 沒有寫入的結果
         */
        fun <T> unchanged(value: T): LedgerCommit<T> = LedgerCommit(value, didWrite = false)
    }
}

/**
 * 建立一個資料庫唯一的寫入器；同一個資料庫有兩個寫入器時，讀取等不到另一個寫入器進行中的寫入
 *
 * @param handle 共用資料庫連線的擁有者
 * @param dispatcher 執行提交的執行緒，不可以是主執行緒
 * @return 新的 [LedgerWriter]
 */
@LedgerAssemblyApi
public fun makeLedgerWriter(handle: DatabaseHandle, dispatcher: CoroutineDispatcher): LedgerWriter =
    LedgerWriter(handle.changes, dispatcher)
