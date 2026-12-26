package com.leoho.buyledger.shared.presentation

/**
 * 辨識副作用的鍵：同一個鍵的 [Effect.Run] 可以一起取消
 *
 * log 只記錄 [logName]，帶參數的鍵也不會寫出參數
 */
public interface EffectKey

/** 寫進 log 的名稱：enum 為值的名稱，其他為型別名稱；`toString()` 可能帶有訂單編號或姓名，不可使用 */
internal val EffectKey.logName: String
    get() = if (this is Enum<*>) name else "${this::class.simpleName}"

/** 副作用的執行環境中，把費時的計算移出主執行緒的部分 */
public interface ComputeScope {

    /**
     * 以計算用的派送器執行 [block]
     *
     * 副作用的本體在主執行緒，費時的計算要放進 [block]
     *
     * @param T 結果的型別
     * @param block 費時的計算
     * @return [block] 的結果
     */
    public suspend fun <T> compute(block: suspend () -> T): T
}

/**
 * [Effect.Run] 的執行環境
 *
 * @param I 意圖的型別
 */
public interface EffectScope<in I : Any> : ComputeScope {

    /**
     * 回到主執行緒處理 [intent]，處理完才返回
     *
     * @param intent 副作用回報的意圖
     * @throws CancellationException 副作用已經取消時，此時 [intent] 不會被處理；處理 [intent] 時取消了自己也會丟出
     */
    public suspend fun emit(intent: I)

    /**
     * 記錄一次讀取失敗；失敗的結果仍要以 [emit] 回報。副作用已經取消時沒有作用
     *
     * @param code 失敗的種類，不可含名稱、備註與金額
     */
    public fun reportLoadFailure(code: String)
}

/**
 * reducer 要求的副作用
 *
 * @param I 副作用回報的意圖型別
 */
public sealed interface Effect<out I : Any> {

    /**
     * 不寫入資料的副作用：[Store.close] 與同鍵的取消都會停止它
     *
     * @param I 回報的意圖型別
     * @property key 取消時使用的鍵
     * @property cancelInFlight 啟動前是否取消同鍵還在執行的副作用
     * @property failureIntent 丟出未預期的例外後要處理的意圖；`null` 時只回報錯誤
     * @property work 要執行的工作，在主執行緒開始
     */
    public class Run<out I : Any>(
        public val key: EffectKey,
        public val cancelInFlight: Boolean,
        public val failureIntent: I?,
        public val work: suspend EffectScope<I>.() -> Unit,
    ) : Effect<I>

    /**
     * 取消同鍵的全部 [Run]
     *
     * @property key 要取消的鍵
     */
    public class Cancel(public val key: EffectKey) : Effect<Nothing>

    /**
     * 會寫入資料的副作用：[Store] 關閉後仍要完成，不能取消，也不取消同鍵的其他副作用
     *
     * 要求寫入的意圖要直接回傳它：改由 [Run] 回報的意圖啟動時，[Store] 一關閉就不會寫入
     *
     * @param I 回報的意圖型別
     * @property key 寫入的鍵，只用於 log 與測試
     * @property failureIntent [work] 丟出未預期的例外時要處理的意圖
     * @property lateFailure [Store] 關閉後才失敗時要不要告知使用者
     * @property work 要執行的寫入，在主執行緒開始
     */
    public class Commit<out I : Any>(
        public val key: EffectKey,
        public val failureIntent: I,
        public val lateFailure: LateFailureNotice = LateFailureNotice.TELL_USER,
        public val work: suspend ComputeScope.() -> CommitResult<I>,
    ) : Effect<I>
}

/** 畫面關閉後才失敗的寫入要不要告知使用者 */
public enum class LateFailureNotice {

    /** 使用者要求的寫入，失敗時由平台告知剛才離開的畫面有一項操作沒有完成 */
    TELL_USER,

    /** 使用者沒有要求的寫入，例如自動結單，只記錄 */
    LOG_ONLY,
}

/**
 * [Effect.Commit] 的結果
 *
 * @param I 意圖的型別
 */
public sealed interface CommitResult<out I : Any> {

    /** [Store] 還開著時要處理的意圖 */
    public val intent: I

    /**
     * 寫入完成
     *
     * @param I 意圖的型別
     * @property intent [Store] 還開著時要處理的意圖
     */
    public class Completed<out I : Any>(override val intent: I) : CommitResult<I>

    /**
     * 寫入失敗，或帳本已經寫好但行事曆事件沒有移除
     *
     * @param I 意圖的型別
     * @property intent [Store] 還開著時要處理的意圖
     * @property code 失敗的種類，[Store] 關閉後交給 [StoreFaultReporter]；不可含使用者資料
     */
    public class Failed<out I : Any>(override val intent: I, public val code: String) : CommitResult<I>
}
