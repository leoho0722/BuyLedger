package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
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

/** 只有名稱的主檔改名的結果 */
public sealed interface LookupRenameOutcome {

    /**
     * 已寫入
     *
     * @property catalog 寫入後的主檔
     */
    public data class Written(val catalog: LookupCatalog) : LookupRenameOutcome

    /** 原本的名稱已經在別處改過或刪除，沒有寫入任何資料 */
    public data object Conflict : LookupRenameOutcome
}

/** 更新付款方式的結果 */
public sealed interface PaymentMethodEditResult {

    /**
     * 已寫入
     *
     * @property catalog 更新後的主檔
     * @property affectedOrders 更新後的訂單，不含照片
     */
    public data class Written(
        val catalog: LookupCatalog,
        val affectedOrders: List<LedgerOrder>,
    ) : PaymentMethodEditResult

    /**
     * 付款方式已經在別處改過，沒有寫入任何資料
     *
     * @property current 資料庫目前的付款方式；已經刪除時為 `null`
     */
    public data class Conflict(val current: PaymentMethodInfo?) : PaymentMethodEditResult
}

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

    /**
     * 要更新的費用項目已經在別處改過，沒有寫入任何資料
     *
     * @property current 資料庫目前的費用項目；已經刪除時為 `null`
     */
    public data class Conflict(val current: FeeItemInfo?) : FeeItemWriteOutcome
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

    /**
     * 要更新的訂單來源已經在別處改過，沒有寫入任何資料
     *
     * @property current 資料庫目前的訂單來源；已經刪除時為 `null`
     */
    public data class Conflict(val current: OrderSourceInfo?) : OrderSourceWriteOutcome
}
