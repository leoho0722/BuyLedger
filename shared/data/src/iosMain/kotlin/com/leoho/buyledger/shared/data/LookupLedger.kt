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
 */
public class LookupLedger internal constructor(
    handle: DatabaseHandle,
    nameCollator: NameCollator,
) {

    private val repository = LookupRepository(handle, nameCollator)

    /** 全部主檔；讀不出來的種類是空清單，並回報原因 */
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

    /** 新增主檔項目；[isCardless] 與 [isBankTransfer] 只用於付款方式 */
    public suspend fun addItem(
        kind: LedgerLookupKind,
        name: String,
        isCardless: Boolean,
        isBankTransfer: Boolean,
    ): CatalogWriteResult = repository
        .addItem(kind.toLookupKind(), LookupItemAddition(name, PaymentMethodFlags(isCardless, isBankTransfer)))
        .toCatalogWriteResult { it.toWritten() }

    /** 刪除主檔項目；訂單保留原本的名稱 */
    public suspend fun removeItem(kind: LedgerLookupKind, name: String): CatalogWriteResult =
        repository.removeItem(kind.toLookupKind(), name).toCatalogWriteResult { it.toWritten() }

    /** 改名並更新訂單；新名稱是空白或沒有改變時回傳 [CatalogWriteResult.Unchanged] */
    public suspend fun renameItem(
        kind: LedgerManagedLookupKind,
        oldName: String,
        newName: String,
    ): CatalogWriteResult = repository
        .renameItem(kind.toLookupManagedKind(), LookupItemRename(oldName, newName))
        .toCatalogWriteResult { it?.toWritten() ?: CatalogWriteResult.Unchanged }

    /** 使用付款方式 [paymentMethod] 的訂單數 */
    public suspend fun countOrders(paymentMethod: String): OrderCountResult =
        when (val counted = repository.countOrders(paymentMethod)) {
            is PersistenceResult.Success -> OrderCountResult.Counted(counted.value)
            is PersistenceResult.Failure -> OrderCountResult.Failed(counted.failure.toLedgerFailure())
        }

    /** 更新付款方式的名稱與分類，並套用到使用它的訂單；[newName] 是空白時回傳 [CatalogWriteResult.Unchanged] */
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

    /** 新增費用項目；值不合法或名稱已被使用時拒絕 */
    public suspend fun addFeeItem(feeItem: RawFeeItem): CatalogWriteResult = feeItem.toFeeItemInfo()
        .flatMapSuccess { repository.addFeeItem(it) }
        .toCatalogWriteResult { it.toCatalogWriteResult() }

    /** 刪除費用項目，並從訂單來源移除；訂單的費用不變 */
    public suspend fun removeFeeItem(name: String): CatalogWriteResult =
        repository.removeFeeItem(name).toCatalogWriteResult { it.toWritten() }

    /** 更新費用項目，改名時一起更新訂單來源與訂單的費用；[originalName] 不存在時新增 */
    public suspend fun updateFeeItem(
        originalName: String,
        edited: RawFeeItem,
        onCollision: LedgerFeeItemCollision,
    ): CatalogWriteResult = edited.toFeeItemInfo()
        .flatMapSuccess { repository.updateFeeItem(originalName, it, onCollision.toPolicy()) }
        .toCatalogWriteResult { it.toCatalogWriteResult() }

    /** 更新訂單來源，改名時一起更新訂單；[originalName] 不存在時新增 */
    public suspend fun updateOrderSource(
        originalName: String,
        edited: RawOrderSource,
        onCollision: LedgerOrderSourceCollision,
    ): CatalogWriteResult = edited.toOrderSourceInfo()
        .flatMapSuccess { repository.updateOrderSource(originalName, it, onCollision.toPolicy()) }
        .toCatalogWriteResult { it.toCatalogWriteResult() }

    /** 讓訂單來源接受一個付款方式，兩者不存在時都會新增 */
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

/** 建立 [LookupLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別 */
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

private fun LedgerLookupKind.toLookupKind(): LookupKind = when (this) {
    LedgerLookupKind.ORDER_SOURCE -> LookupKind.ORDER_SOURCE
    LedgerLookupKind.CATEGORY -> LookupKind.CATEGORY
    LedgerLookupKind.PAYMENT_METHOD -> LookupKind.PAYMENT_METHOD
    LedgerLookupKind.RECONCILIATION_STATUS -> LookupKind.RECONCILIATION_STATUS
}

private fun LedgerManagedLookupKind.toLookupManagedKind(): LookupManagedKind = when (this) {
    LedgerManagedLookupKind.CATEGORY -> LookupManagedKind.CATEGORY
    LedgerManagedLookupKind.RECONCILIATION_STATUS -> LookupManagedKind.RECONCILIATION_STATUS
}

private fun LedgerFeeItemCollision.toPolicy(): FeeItemCollisionPolicy = when (this) {
    LedgerFeeItemCollision.REFUSE -> FeeItemCollisionPolicy.REFUSE
    LedgerFeeItemCollision.MERGE_KEEPING_EXISTING -> FeeItemCollisionPolicy.MERGE_KEEPING_EXISTING
    LedgerFeeItemCollision.MERGE_USING_EDITED -> FeeItemCollisionPolicy.MERGE_USING_EDITED
}

private fun LedgerOrderSourceCollision.toPolicy(): OrderSourceCollisionPolicy = when (this) {
    LedgerOrderSourceCollision.REFUSE -> OrderSourceCollisionPolicy.REFUSE
    LedgerOrderSourceCollision.MERGE -> OrderSourceCollisionPolicy.MERGE
}

private fun <T> PersistenceResult<T>.toCatalogWriteResult(
    transform: (T) -> CatalogWriteResult,
): CatalogWriteResult {
    val converted = mapSuccess(PersistenceFailure::FetchFailed, transform)
    return when (converted) {
        is PersistenceResult.Success -> converted.value
        is PersistenceResult.Failure -> CatalogWriteResult.Failed(converted.failure.toLedgerFailure())
    }
}

private fun LookupCatalog.toRawLookupCatalog(): RawLookupCatalog = RawLookupCatalog(
    categories = categories,
    paymentMethods = paymentMethods.map { it.toRawPaymentMethod() },
    orderSources = orderSourceInfos.map { it.toRawOrderSource() },
    reconciliationStatuses = reconciliationStatuses,
    feeItems = feeItems.map { it.toRawFeeItem() },
)

private fun LookupCatalog.toWritten(affectedOrders: List<LedgerOrder> = emptyList()): CatalogWriteResult =
    CatalogWriteResult.Written(toRawLookupCatalog(), affectedOrders.map { it.toRawOrder() })

private fun FeeItemWriteOutcome.toCatalogWriteResult(): CatalogWriteResult = when (this) {
    is FeeItemWriteOutcome.Written -> catalog.toWritten(affectedOrders)
    is FeeItemWriteOutcome.Rejected -> rejection.toCatalogWriteResult()
}

private fun OrderSourceWriteOutcome.toCatalogWriteResult(): CatalogWriteResult = when (this) {
    is OrderSourceWriteOutcome.Written -> catalog.toWritten()
    is OrderSourceWriteOutcome.Rejected -> rejection.toCatalogWriteResult()
}

private fun FeeItemRejection.toCatalogWriteResult(): CatalogWriteResult = when (this) {
    FeeItemRejection.NameAlreadyUsed -> rejected("nameAlreadyUsed")
    is FeeItemRejection.CalculationLocked -> CatalogWriteResult.Rejected("calculationLocked", referencingOrderSources)
    is FeeItemRejection.InvalidValue -> when (violation) {
        FeeItemViolation.EMPTY_NAME -> rejected("emptyName")
        FeeItemViolation.RATE_OUT_OF_RANGE -> rejected("rateOutOfRange")
        FeeItemViolation.NEGATIVE_FIXED_AMOUNT -> rejected("negativeFixedAmount")
    }
}

private fun OrderSourceRejection.toCatalogWriteResult(): CatalogWriteResult = when (this) {
    OrderSourceRejection.EmptyName -> rejected("emptyName")
    OrderSourceRejection.NameAlreadyUsed -> rejected("nameAlreadyUsed")
    is OrderSourceRejection.InvalidConfiguration -> violation.toCatalogWriteResult()
}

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

private fun rejected(reason: String, vararg names: String): CatalogWriteResult =
    CatalogWriteResult.Rejected(reason, names.toList())
