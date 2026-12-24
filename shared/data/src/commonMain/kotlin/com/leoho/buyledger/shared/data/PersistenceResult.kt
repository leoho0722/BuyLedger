package com.leoho.buyledger.shared.data

import kotlinx.coroutines.CancellationException

/**
 * 讀寫共用資料庫的結果
 *
 * @param T 成功時回傳值的型別
 */
public sealed interface PersistenceResult<out T> {

    /**
     * 成功
     *
     * @param T 回傳值的型別
     * @property value 讀寫的回傳值；沒有內容可以回傳的寫入是 `Unit`
     */
    public data class Success<out T>(val value: T) : PersistenceResult<T>

    /**
     * 失敗；寫入失敗時沒有寫入任何資料
     *
     * @property failure 失敗的原因
     */
    public data class Failure(val failure: PersistenceFailure) : PersistenceResult<Nothing>
}

/** 讀寫共用資料庫失敗的原因 */
public sealed interface PersistenceFailure {

    /** 資料庫沒有開啟，或已經關閉 */
    public data object DatabaseUnavailable : PersistenceFailure

    /**
     * 保存的內容讀不懂
     *
     * @property entity 資料表
     * @property identifier 紀錄的編號或名稱
     * @property field 讀不懂的欄位
     */
    public data class DataCorruption(
        val entity: String,
        val identifier: String,
        val field: String,
    ) : PersistenceFailure

    /**
     * 要寫入的數值超出能保存的範圍，寫進去會讀不回來
     *
     * @property entity 資料表
     * @property identifier 紀錄的編號或名稱
     * @property field 超出範圍的欄位
     */
    public data class UnstorableValue(
        val entity: String,
        val identifier: String,
        val field: String,
    ) : PersistenceFailure

    /**
     * 訂單的照片檔不在，或內容和紀錄不符；沒有要求重算雜湊時只比對大小
     *
     * @property orderId 訂單編號
     * @property sha256 照片的雜湊
     */
    public data class PhotoCorruption(val orderId: String, val sha256: String) : PersistenceFailure

    /**
     * 補回照片時，交出的檔案不是要補的那一張
     *
     * @property sha256 要補回的照片的雜湊
     */
    public data class PhotoContentMismatch(val sha256: String) : PersistenceFailure

    /**
     * 讀取失敗
     *
     * @property cause 原本的例外
     */
    public data class FetchFailed(val cause: Throwable) : PersistenceFailure

    /**
     * 寫入失敗
     *
     * @property cause 原本的例外
     */
    public data class SaveFailed(val cause: Throwable) : PersistenceFailure
}

/**
 * 在讀寫途中中止並回傳 [failure]，由 [DatabaseHandle] 接住；寫入時整個交易會復原
 *
 * @property failure 失敗的原因
 */
internal class PersistenceFailureException(val failure: PersistenceFailure) : Exception()

/**
 * 執行 [block]，丟出的例外轉成失敗，取消照常丟出；`inline` 讓 [block] 可以等待
 *
 * @param T [block] 回傳值的型別
 * @param makeFailure 不是 [PersistenceFailureException] 的例外對應的失敗原因
 * @param block 要執行的讀寫
 * @return 成功時帶有 [block] 的回傳值，丟出例外時是失敗
 * @throws CancellationException [block] 丟出取消時
 */
internal inline fun <T> catchingFailure(
    makeFailure: (Throwable) -> PersistenceFailure,
    block: () -> T,
): PersistenceResult<T> = try {
    PersistenceResult.Success(block())
} catch (error: CancellationException) {
    throw error
} catch (error: PersistenceFailureException) {
    PersistenceResult.Failure(error.failure)
} catch (error: Exception) {
    PersistenceResult.Failure(makeFailure(error))
}
