package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * 帳本寫入的唯一入口：依到達的順序一次提交一筆，並在提交前後呼叫寫回掛勾
 *
 * 開始等待之後不受取消影響：寫入照常完成，呼叫端收到真正的結果
 *
 * @property changes 寫入之後要加一的變更序號
 * @property writeBackPolicy 是否一定要接上寫回掛勾才能寫入
 * @param dispatcher 執行提交的執行緒，不可以是主執行緒
 */
public class LedgerWriter internal constructor(
    private val changes: LedgerChanges,
    private val writeBackPolicy: WriteBackPolicy,
    dispatcher: CoroutineDispatcher,
) {

    /** 一次只執行一件工作的執行緒，讓呼叫依到達的順序排隊 */
    private val serialDispatcher = dispatcher.limitedParallelism(1)

    /** 提交與排他區段共用的鎖；和 [DatabaseHandle] 的鎖同時持有時，一定先取得這一個 */
    private val mutex = Mutex()

    /** 已經接上的寫回掛勾，還沒接上時為 `null` */
    private val writeBack = MutableStateFlow<LegacyWriteBack?>(null)

    /**
     * 接上寫回掛勾；只能接一次
     *
     * @param writeBack 要接上的掛勾
     * @return 已接上時為 `true`；先前已經接過時為 `false`，維持原本的掛勾
     */
    public fun attachWriteBack(writeBack: LegacyWriteBack): Boolean =
        this.writeBack.compareAndSet(expect = null, update = writeBack)

    /**
     * 等進行中的寫入結束後執行 [work]，執行期間新的寫入等待
     *
     * [work] 不可以寫入帳本，也不可以再呼叫這個函式：兩者都在等同一個鎖，會永遠等不到
     *
     * [work] 的結果由平台的物件自己保存，丟出的錯誤會被忽略
     *
     * @param work 要執行的工作
     */
    public suspend fun runExclusive(work: ExclusiveWork) {
        inOrder { callPlatform(onFailure = {}) { work.run() } }
    }

    /**
     * 提交一筆寫入
     *
     * @param T 寫入的回傳值型別
     * @param commit 執行一個交易，回傳交易的結果
     * @return [commit] 的結果；它丟出例外 (包含取消)，或需要寫回而還沒接上掛勾時，是 [PersistenceFailure.SaveFailed]
     */
    internal suspend fun <T> write(
        commit: suspend () -> PersistenceResult<LedgerCommit<T>>,
    ): PersistenceResult<T> = inOrder {
        val writeBack = writeBack.value
        if (writeBack == null && writeBackPolicy == WriteBackPolicy.REQUIRED) {
            val cause = IllegalStateException("寫回掛勾還沒接上")
            return@inOrder PersistenceResult.Failure(PersistenceFailure.SaveFailed(cause))
        }
        val sequence = writeBack?.beginWrite()
        val result = try {
            commit()
        } catch (error: Throwable) {
            PersistenceResult.Failure(PersistenceFailure.SaveFailed(error))
        }
        if (writeBack != null && sequence != null) {
            writeBack.finishWrite(sequence, result.operation, result.resultCode)
        }
        // 寫回要先排好才通知：收到通知後開始的比對，才會等到這一筆寫回
        if (result.resultCode == WriteResultCode.WRITTEN) changes.advance()
        when (result) {
            is PersistenceResult.Success -> PersistenceResult.Success(result.value.value)
            is PersistenceResult.Failure -> result
        }
    }

    /**
     * 等先前送出的寫入結束後讀取，讀到的內容一定包含它們
     *
     * 不呼叫寫回掛勾，也不推進變更序號；等待途中可以取消。在 [runExclusive] 的工作內呼叫會永遠等不到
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
 * @property didWrite 是否真的寫入
 * @property operation 要在平台資料庫重做的寫入；沒有寫入時為 `null`
 */
internal class LedgerCommit<out T> private constructor(
    val value: T,
    val didWrite: Boolean,
    val operation: WriteBackOperation?,
) {

    /** 建立兩種結果的函式 */
    companion object {

        /**
         * 已經寫入
         *
         * 寫回操作在交易內建好，換算失敗時整個交易才會復原
         *
         * @param T 回傳值的型別
         * @param value 交給呼叫端的回傳值
         * @param operation 要在平台資料庫重做的寫入
         * @return 已寫入的結果
         */
        fun <T> written(value: T, operation: WriteBackOperation): LedgerCommit<T> =
            LedgerCommit(value, didWrite = true, operation)

        /**
         * 沒有改變任何資料，例如被業務規則拒絕
         *
         * @param T 回傳值的型別
         * @param value 交給呼叫端的回傳值
         * @return 沒有寫入的結果
         */
        fun <T> unchanged(value: T): LedgerCommit<T> = LedgerCommit(value, didWrite = false, operation = null)
    }
}

/** 一筆寫入的結果，交給寫回掛勾 */
public enum class WriteResultCode {

    /** 已經寫入，平台要重做 */
    WRITTEN,

    /** 沒有改變任何資料，例如被業務規則拒絕，或要刪除的資料不存在 */
    REJECTED,

    /** 交易失敗，沒有寫入 */
    FAILED,
}

/** 寫入是否要寫回平台原有的資料庫 */
public enum class WriteBackPolicy {

    /** 接上寫回掛勾之前的寫入都失敗，才不會只寫共用資料庫 */
    REQUIRED,

    /** 平台沒有原有的資料庫，不需要寫回 */
    NOT_USED,
}

/**
 * 每筆寫入前後在提交佇列內呼叫的掛勾，由平台實作
 *
 * 可能在任何執行緒被呼叫；兩個成員都要立刻返回，等待會擋住之後的寫入
 */
public interface LegacyWriteBack {

    /**
     * 即將開始一筆寫入；平台先存下序號，App 中途結束時才看得出兩邊可能不同
     *
     * @return 這一筆寫入的序號
     */
    public fun beginWrite(): Long

    /**
     * 一筆寫入結束
     *
     * @param sequence [beginWrite] 回傳的序號
     * @param operation 要重做的寫入；沒有寫入時為 `null`
     * @param resultCode 寫入的結果
     */
    public fun finishWrite(sequence: Long, operation: WriteBackOperation?, resultCode: WriteResultCode)
}

/** 以 [LedgerWriter.runExclusive] 執行的工作，由平台實作 */
public interface ExclusiveWork {

    /** 執行工作；執行期間沒有任何帳本寫入，所以要盡快返回 */
    public suspend fun run()
}

/**
 * 建立一個資料庫唯一的寫入器；同一個資料庫有兩個寫入器時，寫回的順序會和提交的順序不同
 *
 * @param handle 共用資料庫連線的擁有者
 * @param writeBackPolicy 是否一定要接上寫回掛勾才能寫入
 * @param dispatcher 執行提交的執行緒，不可以是主執行緒
 * @return 新的 [LedgerWriter]
 */
@LedgerAssemblyApi
public fun makeLedgerWriter(
    handle: DatabaseHandle,
    writeBackPolicy: WriteBackPolicy,
    dispatcher: CoroutineDispatcher,
): LedgerWriter = LedgerWriter(handle.changes, writeBackPolicy, dispatcher)

/** 這個結果要在平台資料庫重做的寫入；沒有寫入時為 `null` */
private val PersistenceResult<LedgerCommit<*>>.operation: WriteBackOperation?
    get() = (this as? PersistenceResult.Success)?.value?.operation

/** 這個結果交給寫回掛勾的代碼 */
private val PersistenceResult<LedgerCommit<*>>.resultCode: WriteResultCode
    get() = when (this) {
        is PersistenceResult.Success -> if (value.didWrite) WriteResultCode.WRITTEN else WriteResultCode.REJECTED
        is PersistenceResult.Failure -> WriteResultCode.FAILED
    }
