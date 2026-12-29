package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LookupCatalog

/**
 * 交給平台的主檔讀取，每個函式呼叫 [LookupRepository] 的同名函式
 *
 * @property repository 實際讀取主檔的 repository
 */
public class LookupLedger internal constructor(private val repository: LookupRepository) {

    /**
     * 讀取全部主檔
     *
     * 讀到的內容轉不成交給平台的型別時，全部種類都視為讀取失敗
     *
     * @return 主檔與讀取失敗的原因；讀不出來的種類是空清單
     */
    public suspend fun fetchCatalog(): RawCatalogRead {
        val read = repository.fetchCatalog()
        val converted = catchingFailure(PersistenceFailure::FetchFailed) { read.catalog.toRawLookupCatalog() }
        return when (converted) {
            is PersistenceResult.Success -> RawCatalogRead(
                catalog = converted.value,
                failures = read.failures.map { (kind, failure) -> RawCatalogFailure(kind, failure.toLedgerFailure()) },
            )

            is PersistenceResult.Failure -> RawCatalogRead(
                catalog = LookupCatalog().toRawLookupCatalog(),
                failures = LookupCatalogKind.entries.map { RawCatalogFailure(it, converted.failure.toLedgerFailure()) },
            )
        }
    }

    /**
     * 計算使用某個付款方式的訂單數
     *
     * @param paymentMethod 付款方式名稱
     * @return 訂單數；讀取失敗時是 [OrderCountResult.Failed]
     */
    public suspend fun countOrders(paymentMethod: String): OrderCountResult =
        when (val counted = repository.countOrders(paymentMethod)) {
            is PersistenceResult.Success -> OrderCountResult.Counted(counted.value)
            is PersistenceResult.Failure -> OrderCountResult.Failed(counted.failure.toLedgerFailure())
        }
}

/**
 * 建立 [LookupLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param repository 實際讀取主檔的 repository
 * @return 新的 [LookupLedger]
 */
public fun makeLookupLedger(repository: LookupRepository): LookupLedger = LookupLedger(repository)

/**
 * 轉成交給平台的主檔
 *
 * @return 各清單順序不變的主檔
 */
private fun LookupCatalog.toRawLookupCatalog(): RawLookupCatalog = RawLookupCatalog(
    categories = categories,
    paymentMethods = paymentMethods.map { it.toRawPaymentMethod() },
    orderSources = orderSourceInfos.map { it.toRawOrderSource() },
    reconciliationStatuses = reconciliationStatuses,
    feeItems = feeItems.map { it.toRawFeeItem() },
)
