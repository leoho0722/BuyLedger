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

/** 寫入主檔的結果 */
public sealed interface CatalogWriteResult {

    /**
     * 已寫入
     *
     * @property catalog 寫入後的主檔
     * @property affectedOrders 跟著改寫的訂單，依編號排序、不含照片；只有付款方式與費用項目的編輯會回報
     */
    public data class Written(
        val catalog: RawLookupCatalog,
        val affectedOrders: List<RawOrder>,
    ) : CatalogWriteResult

    /** 新名稱是空白或沒有改變，沒有寫入 */
    public data object Unchanged : CatalogWriteResult

    /** 只有名稱的主檔已經在別處改名或刪除，沒有寫入任何資料 */
    public data object NameConflict : CatalogWriteResult

    /**
     * 付款方式已經在別處改過，沒有寫入任何資料
     *
     * @property current 目前保存的付款方式；已經刪除時為 `null`
     */
    public data class PaymentMethodConflict(val current: RawPaymentMethod?) : CatalogWriteResult

    /**
     * 費用項目已經在別處改過，沒有寫入任何資料
     *
     * @property current 目前保存的費用項目；已經刪除時為 `null`
     */
    public data class FeeItemConflict(val current: RawFeeItem?) : CatalogWriteResult

    /**
     * 訂單來源已經在別處改過，沒有寫入任何資料
     *
     * @property current 目前保存的訂單來源；已經刪除時為 `null`
     */
    public data class OrderSourceConflict(val current: RawOrderSource?) : CatalogWriteResult

    /**
     * 被業務規則拒絕，沒有寫入任何資料
     *
     * @property reason 原因的代碼：`emptyName`、`nameAlreadyUsed`、`calculationLocked`、`rateOutOfRange`、
     * `negativeFixedAmount`、`feeItemOnSourceAndPaymentMethod`、`duplicateFeeItem`、
     * `duplicateAcceptedPaymentMethod`、`unknownFeeItem`、`unknownPaymentMethod` 或 `invalidValue`
     * @property names 造成違反的名稱，例如鎖住計算方式的訂單來源；原因沒有帶名稱時是空清單
     */
    public data class Rejected(
        val reason: String,
        val names: List<String>,
    ) : CatalogWriteResult

    /**
     * 失敗；沒有寫入任何資料
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : CatalogWriteResult
}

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
