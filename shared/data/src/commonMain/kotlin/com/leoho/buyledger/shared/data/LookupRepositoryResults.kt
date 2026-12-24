package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.domain.FeeItemRejection
import com.leoho.buyledger.shared.domain.OrderSourceRejection

/** 可以各自讀取失敗的主檔種類 */
public enum class LookupCatalogKind {

    /** 訂單來源 */
    ORDER_SOURCE,

    /** 商品類別 */
    CATEGORY,

    /** 付款方式 */
    PAYMENT_METHOD,

    /** 對帳狀態 */
    RECONCILIATION_STATUS,

    /** 費用項目 */
    FEE_ITEM,
}

/**
 * 讀取全部主檔的結果
 *
 * @property catalog 讀到的主檔；讀取失敗的種類是空清單，不可以當作沒有資料
 * @property failures 讀取失敗的種類與原因
 */
public data class LookupCatalogReadResult(
    val catalog: LookupCatalog,
    val failures: Map<LookupCatalogKind, PersistenceFailure>,
)

/**
 * 更新付款方式的結果
 *
 * @property catalog 更新後的主檔
 * @property affectedOrders 更新後的訂單，不含照片
 */
public data class PaymentMethodEditResult(
    val catalog: LookupCatalog,
    val affectedOrders: List<LedgerOrder>,
)

/** 新增或更新費用項目的結果 */
public sealed interface FeeItemWriteOutcome {

    /**
     * 已寫入
     *
     * @property catalog 寫入後的主檔
     * @property affectedOrders 費用跟著改名的訂單，不含照片
     */
    public data class Written(
        val catalog: LookupCatalog,
        val affectedOrders: List<LedgerOrder>,
    ) : FeeItemWriteOutcome

    /**
     * 被業務規則拒絕，沒有寫入任何資料
     *
     * @property rejection 拒絕的原因
     */
    public data class Rejected(val rejection: FeeItemRejection) : FeeItemWriteOutcome
}

/** 更新訂單來源的結果 */
public sealed interface OrderSourceWriteOutcome {

    /**
     * 已寫入
     *
     * @property catalog 寫入後的主檔
     */
    public data class Written(val catalog: LookupCatalog) : OrderSourceWriteOutcome

    /**
     * 被業務規則拒絕，沒有寫入任何資料
     *
     * @property rejection 拒絕的原因
     */
    public data class Rejected(val rejection: OrderSourceRejection) : OrderSourceWriteOutcome
}
