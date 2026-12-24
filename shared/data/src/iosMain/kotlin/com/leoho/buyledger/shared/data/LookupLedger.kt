package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.FeeItemRejection
import com.leoho.buyledger.shared.domain.FeeItemViolation
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import com.leoho.buyledger.shared.domain.OrderSourceConfigurationViolation
import com.leoho.buyledger.shared.domain.OrderSourceRejection

/**
 * 交給平台的主檔讀寫，每個函式呼叫 [LookupRepository] 的同名函式
 *
 * 交進來的值讀不懂時回傳失敗，不寫入任何資料
 *
 * @param handle 共用資料庫的連線
 * @param nameCollator 名稱在畫面上的排序規則
 */
public class LookupLedger internal constructor(
    handle: DatabaseHandle,
    nameCollator: NameCollator,
) {

    /** 實際讀寫主檔的 repository */
    private val repository = LookupRepository(handle, nameCollator)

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
     * 新增主檔項目
     *
     * 名稱是空白時不寫入；已有相同名稱時只有付款方式會更新分類
     *
     * @param kind 主檔種類
     * @param name 項目名稱，頭尾空白會去掉
     * @param isCardless 是否為無卡付款，只用於付款方式
     * @param isBankTransfer 是否為銀行匯款，只用於付款方式
     * @return 寫入後的主檔，沒有新增項目時也是 [CatalogWriteResult.Written]；失敗時是 [CatalogWriteResult.Failed]
     */
    public suspend fun addItem(
        kind: LedgerLookupKind,
        name: String,
        isCardless: Boolean,
        isBankTransfer: Boolean,
    ): CatalogWriteResult = repository
        .addItem(kind.toLookupKind(), LookupItemAddition(name, PaymentMethodFlags(isCardless, isBankTransfer)))
        .toCatalogWriteResult { it.toWritten() }

    /**
     * 刪除主檔項目；訂單保留原本的名稱，付款方式另外從訂單來源移除
     *
     * @param kind 主檔種類
     * @param name 要刪除的項目名稱
     * @return 寫入後的主檔；失敗時是 [CatalogWriteResult.Failed]
     */
    public suspend fun removeItem(kind: LedgerLookupKind, name: String): CatalogWriteResult =
        repository.removeItem(kind.toLookupKind(), name).toCatalogWriteResult { it.toWritten() }

    /**
     * 改名並更新訂單；新名稱已存在時併入它
     *
     * @param kind 主檔種類
     * @param oldName 改名前的名稱
     * @param newName 新名稱，頭尾空白會去掉
     * @return 寫入後的主檔；新名稱是空白或沒有改變時不寫入，回傳 [CatalogWriteResult.Unchanged]；失敗時是
     *     [CatalogWriteResult.Failed]
     */
    public suspend fun renameItem(
        kind: LedgerManagedLookupKind,
        oldName: String,
        newName: String,
    ): CatalogWriteResult = repository
        .renameItem(kind.toLookupManagedKind(), LookupItemRename(oldName, newName))
        .toCatalogWriteResult { it?.toWritten() ?: CatalogWriteResult.Unchanged }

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

    /**
     * 更新付款方式的名稱與分類，並套用到使用它的訂單
     *
     * [newName] 已存在時併入它，分類改用傳入的值；名稱沒有改變時仍會更新分類
     *
     * @param originalName 編輯前的名稱
     * @param newName 編輯後的名稱，頭尾空白會去掉
     * @param isCardless 是否為無卡付款
     * @param isBankTransfer 是否為銀行匯款
     * @return 寫入後的主檔與改寫的訂單；[newName] 是空白時不寫入，回傳 [CatalogWriteResult.Unchanged]；失敗時是
     *     [CatalogWriteResult.Failed]
     */
    public suspend fun applyPaymentMethodEdit(
        originalName: String,
        newName: String,
        isCardless: Boolean,
        isBankTransfer: Boolean,
    ): CatalogWriteResult = repository
        .applyPaymentMethodEdit(originalName, newName, PaymentMethodFlags(isCardless, isBankTransfer))
        .toCatalogWriteResult { edit ->
            edit?.let { it.catalog.toWritten(it.affectedOrders) } ?: CatalogWriteResult.Unchanged
        }

    /**
     * 新增費用項目
     *
     * @param feeItem 要新增的費用項目，名稱的頭尾空白會去掉
     * @return 寫入後的主檔；值不合法或名稱已被使用時是 [CatalogWriteResult.Rejected]，值讀不懂或寫入失敗時是
     *     [CatalogWriteResult.Failed]
     */
    public suspend fun addFeeItem(feeItem: RawFeeItem): CatalogWriteResult = feeItem.toFeeItemInfo()
        .flatMapSuccess { repository.addFeeItem(it) }
        .toCatalogWriteResult { it.toCatalogWriteResult() }

    /**
     * 刪除費用項目，並從訂單來源移除；訂單的費用不變
     *
     * @param name 要刪除的費用項目名稱
     * @return 寫入後的主檔；失敗時是 [CatalogWriteResult.Failed]
     */
    public suspend fun removeFeeItem(name: String): CatalogWriteResult =
        repository.removeFeeItem(name).toCatalogWriteResult { it.toWritten() }

    /**
     * 更新費用項目，改名時一起更新訂單來源與訂單的費用；[originalName] 不存在時新增
     *
     * @param originalName 編輯前的名稱
     * @param edited 編輯後的費用項目，名稱的頭尾空白會去掉
     * @param onCollision 新名稱和另一個費用項目撞名時的處理方式
     * @return 寫入後的主檔與改寫的訂單；被業務規則拒絕時是 [CatalogWriteResult.Rejected]，值讀不懂或寫入失敗時是
     *     [CatalogWriteResult.Failed]
     */
    public suspend fun updateFeeItem(
        originalName: String,
        edited: RawFeeItem,
        onCollision: LedgerFeeItemCollision,
    ): CatalogWriteResult = edited.toFeeItemInfo()
        .flatMapSuccess { repository.updateFeeItem(originalName, it, onCollision.toPolicy()) }
        .toCatalogWriteResult { it.toCatalogWriteResult() }

    /**
     * 更新訂單來源，改名時一起更新訂單；[originalName] 不存在時新增
     *
     * @param originalName 編輯前的名稱
     * @param edited 編輯後的訂單來源，名稱的頭尾空白會去掉
     * @param onCollision 新名稱和另一個訂單來源撞名時的處理方式
     * @return 寫入後的主檔，不列出改名的訂單；被業務規則拒絕時是 [CatalogWriteResult.Rejected]，值讀不懂或寫入失敗時是
     *     [CatalogWriteResult.Failed]
     */
    public suspend fun updateOrderSource(
        originalName: String,
        edited: RawOrderSource,
        onCollision: LedgerOrderSourceCollision,
    ): CatalogWriteResult = edited.toOrderSourceInfo()
        .flatMapSuccess { repository.updateOrderSource(originalName, it, onCollision.toPolicy()) }
        .toCatalogWriteResult { it.toCatalogWriteResult() }

    /**
     * 讓訂單來源接受一個付款方式，兩者不存在時都會新增
     *
     * 已有的付款方式保留原本的分類。付款方式的名稱是空白時不寫入；只有訂單來源的名稱是空白時，仍會新增付款方式
     *
     * @param orderSourceName 訂單來源名稱，頭尾空白會去掉
     * @param name 付款方式名稱，頭尾空白會去掉
     * @param isCardless 是否為無卡付款，只在新增付款方式時使用
     * @param isBankTransfer 是否為銀行匯款，只在新增付款方式時使用
     * @return 寫入後的主檔；失敗時是 [CatalogWriteResult.Failed]
     */
    public suspend fun addAcceptedPaymentMethod(
        orderSourceName: String,
        name: String,
        isCardless: Boolean,
        isBankTransfer: Boolean,
    ): CatalogWriteResult = repository
        .addAcceptedPaymentMethod(
            orderSourceName,
            LookupItemAddition(name, PaymentMethodFlags(isCardless, isBankTransfer)),
        )
        .toCatalogWriteResult { it.toWritten() }
}

/**
 * 建立 [LookupLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫的連線
 * @param nameCollator 名稱在畫面上的排序規則
 * @return 新的 [LookupLedger]
 */
public fun makeLookupLedger(handle: DatabaseHandle, nameCollator: NameCollator): LookupLedger =
    LookupLedger(handle, nameCollator)

/** 訂單會以名稱引用的四種主檔 */
public enum class LedgerLookupKind {

    /** 訂單來源 */
    ORDER_SOURCE,

    /** 商品類別 */
    CATEGORY,

    /** 付款方式 */
    PAYMENT_METHOD,

    /** 對帳狀態 */
    RECONCILIATION_STATUS,
}

/** 只有名稱、可以直接改名的主檔 */
public enum class LedgerManagedLookupKind {

    /** 商品類別 */
    CATEGORY,

    /** 對帳狀態 */
    RECONCILIATION_STATUS,
}

/** 費用項目的新名稱和另一個費用項目撞名時的處理方式 */
public enum class LedgerFeeItemCollision {

    /** 拒絕寫入 */
    REFUSE,

    /** 併入既有的項目，保留既有項目的設定 */
    MERGE_KEEPING_EXISTING,

    /** 併入既有的項目，改用編輯後的設定 */
    MERGE_USING_EDITED,
}

/** 訂單來源的新名稱和另一個訂單來源撞名時的處理方式 */
public enum class LedgerOrderSourceCollision {

    /** 拒絕寫入 */
    REFUSE,

    /** 併入既有的訂單來源 */
    MERGE,
}

/**
 * 轉成業務規則使用的主檔種類
 *
 * @return 同名的 [LookupKind]
 */
private fun LedgerLookupKind.toLookupKind(): LookupKind = when (this) {
    LedgerLookupKind.ORDER_SOURCE -> LookupKind.ORDER_SOURCE
    LedgerLookupKind.CATEGORY -> LookupKind.CATEGORY
    LedgerLookupKind.PAYMENT_METHOD -> LookupKind.PAYMENT_METHOD
    LedgerLookupKind.RECONCILIATION_STATUS -> LookupKind.RECONCILIATION_STATUS
}

/**
 * 轉成業務規則使用的可改名主檔種類
 *
 * @return 同名的 [LookupManagedKind]
 */
private fun LedgerManagedLookupKind.toLookupManagedKind(): LookupManagedKind = when (this) {
    LedgerManagedLookupKind.CATEGORY -> LookupManagedKind.CATEGORY
    LedgerManagedLookupKind.RECONCILIATION_STATUS -> LookupManagedKind.RECONCILIATION_STATUS
}

/**
 * 轉成費用項目的撞名處理規則
 *
 * @return 同名的 [FeeItemCollisionPolicy]
 */
private fun LedgerFeeItemCollision.toPolicy(): FeeItemCollisionPolicy = when (this) {
    LedgerFeeItemCollision.REFUSE -> FeeItemCollisionPolicy.REFUSE
    LedgerFeeItemCollision.MERGE_KEEPING_EXISTING -> FeeItemCollisionPolicy.MERGE_KEEPING_EXISTING
    LedgerFeeItemCollision.MERGE_USING_EDITED -> FeeItemCollisionPolicy.MERGE_USING_EDITED
}

/**
 * 轉成訂單來源的撞名處理規則
 *
 * @return 同名的 [OrderSourceCollisionPolicy]
 */
private fun LedgerOrderSourceCollision.toPolicy(): OrderSourceCollisionPolicy = when (this) {
    LedgerOrderSourceCollision.REFUSE -> OrderSourceCollisionPolicy.REFUSE
    LedgerOrderSourceCollision.MERGE -> OrderSourceCollisionPolicy.MERGE
}

/**
 * 把讀寫結果轉成交給平台的寫入結果
 *
 * @param T 成功內容的型別
 * @param transform 把成功內容轉成寫入結果的函式
 * @return [transform] 的結果；原本就失敗或 [transform] 丟出例外時是 [CatalogWriteResult.Failed]
 */
private fun <T> PersistenceResult<T>.toCatalogWriteResult(
    transform: (T) -> CatalogWriteResult,
): CatalogWriteResult {
    val converted = mapSuccess(PersistenceFailure::FetchFailed, transform)
    return when (converted) {
        is PersistenceResult.Success -> converted.value
        is PersistenceResult.Failure -> CatalogWriteResult.Failed(converted.failure.toLedgerFailure())
    }
}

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

/**
 * 組成已寫入的結果
 *
 * @param affectedOrders 跟著改寫的訂單
 * @return 帶有這份主檔與 [affectedOrders] 的 [CatalogWriteResult.Written]
 */
private fun LookupCatalog.toWritten(affectedOrders: List<LedgerOrder> = emptyList()): CatalogWriteResult =
    CatalogWriteResult.Written(toRawLookupCatalog(), affectedOrders.map { it.toRawOrder() })

/**
 * 把費用項目的寫入結果轉成交給平台的結果
 *
 * @return [CatalogWriteResult.Written] 或 [CatalogWriteResult.Rejected]
 */
private fun FeeItemWriteOutcome.toCatalogWriteResult(): CatalogWriteResult = when (this) {
    is FeeItemWriteOutcome.Written -> catalog.toWritten(affectedOrders)
    is FeeItemWriteOutcome.Rejected -> rejection.toCatalogWriteResult()
}

/**
 * 把訂單來源的寫入結果轉成交給平台的結果
 *
 * @return 不列出訂單的 [CatalogWriteResult.Written]，或 [CatalogWriteResult.Rejected]
 */
private fun OrderSourceWriteOutcome.toCatalogWriteResult(): CatalogWriteResult = when (this) {
    is OrderSourceWriteOutcome.Written -> catalog.toWritten()
    is OrderSourceWriteOutcome.Rejected -> rejection.toCatalogWriteResult()
}

/**
 * 把費用項目的拒絕原因轉成代碼
 *
 * @return 拒絕結果；只有計算方式被鎖住時帶有訂單來源名稱
 */
private fun FeeItemRejection.toCatalogWriteResult(): CatalogWriteResult = when (this) {
    FeeItemRejection.NameAlreadyUsed -> rejected("nameAlreadyUsed")
    is FeeItemRejection.CalculationLocked -> CatalogWriteResult.Rejected("calculationLocked", referencingOrderSources)
    is FeeItemRejection.InvalidValue -> when (violation) {
        FeeItemViolation.EMPTY_NAME -> rejected("emptyName")
        FeeItemViolation.RATE_OUT_OF_RANGE -> rejected("rateOutOfRange")
        FeeItemViolation.NEGATIVE_FIXED_AMOUNT -> rejected("negativeFixedAmount")
    }
}

/**
 * 把訂單來源的拒絕原因轉成代碼
 *
 * @return 拒絕結果；只有設定違反規則時帶有名稱
 */
private fun OrderSourceRejection.toCatalogWriteResult(): CatalogWriteResult = when (this) {
    OrderSourceRejection.EmptyName -> rejected("emptyName")
    OrderSourceRejection.NameAlreadyUsed -> rejected("nameAlreadyUsed")
    is OrderSourceRejection.InvalidConfiguration -> violation.toCatalogWriteResult()
}

/**
 * 把訂單來源的設定違規轉成代碼
 *
 * @return 帶有造成違規的費用項目或付款方式名稱的拒絕結果
 */
private fun OrderSourceConfigurationViolation.toCatalogWriteResult(): CatalogWriteResult = when (this) {
    is OrderSourceConfigurationViolation.FeeItemOnSourceAndPaymentMethod ->
        rejected("feeItemOnSourceAndPaymentMethod", feeItemName)
    is OrderSourceConfigurationViolation.DuplicateFeeItem -> rejected("duplicateFeeItem", feeItemName)
    is OrderSourceConfigurationViolation.DuplicateAcceptedPaymentMethod ->
        rejected("duplicateAcceptedPaymentMethod", paymentMethodName)
    is OrderSourceConfigurationViolation.UnknownFeeItem -> rejected("unknownFeeItem", feeItemName)
    is OrderSourceConfigurationViolation.UnknownPaymentMethod -> rejected("unknownPaymentMethod", paymentMethodName)
    is OrderSourceConfigurationViolation.InvalidValue -> rejected("invalidValue", feeItemName)
}

/**
 * 建立拒絕結果
 *
 * @param reason 原因的代碼，見 [CatalogWriteResult.Rejected]
 * @param names 造成違反的名稱
 * @return 帶有原因與名稱的 [CatalogWriteResult.Rejected]
 */
private fun rejected(reason: String, vararg names: String): CatalogWriteResult =
    CatalogWriteResult.Rejected(reason, names.toList())
