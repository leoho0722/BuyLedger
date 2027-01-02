package com.leoho.buyledger.shared.data

/**
 * 交給平台的訂單讀取，每個函式呼叫 [OrderRepository] 的同名函式
 *
 * @property repository 實際讀取訂單的 repository
 */
public class OrderLedger internal constructor(private val repository: OrderRepository) {

    /**
     * 讀取全部訂單
     *
     * @return 順序和 [OrderRepository.fetchOrders] 相同、不含照片的訂單；失敗時是 [OrdersReadResult.Failed]
     */
    public suspend fun fetchOrders(): OrdersReadResult {
        val read = repository
            .fetchOrders()
            .mapSuccess(PersistenceFailure::FetchFailed) { orders -> orders.map { it.toRawOrder() } }
        return when (read) {
            is PersistenceResult.Success -> OrdersReadResult.Loaded(read.value)
            is PersistenceResult.Failure -> OrdersReadResult.Failed(read.failure.toLedgerFailure())
        }
    }
}

/**
 * 建立 [OrderLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param repository 實際讀取訂單的 repository
 * @return 新的 [OrderLedger]
 */
public fun makeOrderLedger(repository: OrderRepository): OrderLedger = OrderLedger(repository)

/** 讀取全部訂單的結果 */
public sealed interface OrdersReadResult {

    /**
     * 讀取成功
     *
     * @property orders 全部訂單，不含照片
     */
    public data class Loaded(val orders: List<RawOrder>) : OrdersReadResult

    /**
     * 讀取失敗
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : OrdersReadResult
}

/**
 * 串接下一個可能失敗的操作
 *
 * @param T 原本內容的型別
 * @param R 下一個操作的內容型別
 * @param transform 成功時以內容執行的操作
 * @return 成功時是 [transform] 的結果，失敗時是原本的失敗原因
 */
internal inline fun <T, R> PersistenceResult<T>.flatMapSuccess(
    transform: (T) -> PersistenceResult<R>,
): PersistenceResult<R> = when (this) {
    is PersistenceResult.Success -> transform(value)
    is PersistenceResult.Failure -> PersistenceResult.Failure(failure)
}

/**
 * 成功時轉換內容，轉換丟出的例外轉成失敗
 *
 * @param T 原本內容的型別
 * @param R 轉換後內容的型別
 * @param makeFailure 不是 [PersistenceFailureException] 的例外對應的失敗原因
 * @param transform 轉換內容的函式
 * @return 轉換後的內容；原本就失敗時是原本的失敗原因
 */
internal inline fun <T, R> PersistenceResult<T>.mapSuccess(
    makeFailure: (Throwable) -> PersistenceFailure,
    transform: (T) -> R,
): PersistenceResult<R> = flatMapSuccess { catchingFailure(makeFailure) { transform(it) } }
