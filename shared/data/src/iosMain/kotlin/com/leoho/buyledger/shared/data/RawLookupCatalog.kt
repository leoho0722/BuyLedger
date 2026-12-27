package com.leoho.buyledger.shared.data

/**
 * 交給平台的五種主檔，各清單的順序和 [LookupRepository] 回傳的相同
 *
 * @property categories 商品類別名稱
 * @property paymentMethods 付款方式
 * @property orderSources 訂單來源
 * @property reconciliationStatuses 對帳狀態名稱
 * @property feeItems 費用項目
 */
public data class RawLookupCatalog(
    val categories: List<String>,
    val paymentMethods: List<RawPaymentMethod>,
    val orderSources: List<RawOrderSource>,
    val reconciliationStatuses: List<String>,
    val feeItems: List<RawFeeItem>,
)

/**
 * 一種主檔讀取失敗
 *
 * @property kind 主檔種類
 * @property failure 失敗的原因
 */
public data class RawCatalogFailure(
    val kind: LookupCatalogKind,
    val failure: LedgerFailure,
)

/**
 * 讀取全部主檔的結果
 *
 * @property catalog 讀到的主檔；讀取失敗的種類是空清單，不可以當作沒有資料
 * @property failures 讀取失敗的種類，依 [LookupCatalogKind] 宣告的順序
 */
public data class RawCatalogRead(
    val catalog: RawLookupCatalog,
    val failures: List<RawCatalogFailure>,
)

/** 計算訂單數的結果 */
public sealed interface OrderCountResult {

    /**
     * 計算成功
     *
     * @property count 訂單數
     */
    public data class Counted(val count: Int) : OrderCountResult

    /**
     * 讀取失敗
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : OrderCountResult
}
