package com.leoho.buyledger.shared.presentation.lookups

import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.FeeItemWriteOutcome
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.LookupRenameOutcome
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.PaymentMethodEditResult
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy

/**
 * 由測試決定結果的主檔操作，並依呼叫順序記下函式與參數；不模擬寫入後的內容
 *
 * @property catalog 讀到的主檔，也是寫入成功時回傳的主檔
 */
internal class FakeLookupEdits(var catalog: LookupCatalog) : LookupEdits {

    /** 依順序記下的呼叫，每一筆是函式名稱與參數 */
    val calls = mutableListOf<List<Any>>()

    /** 依順序記下的寫入，不含讀取主檔 */
    val writes: List<List<Any>> get() = calls.filter { it.first() != "fetchCurrentCatalog" }

    /** 每次呼叫返回之前執行，測試用它讓操作停在途中 */
    var beforeReturn: suspend () -> Unit = {}

    /** 讀取全部主檔的結果；`null` 時成功讀到 [catalog] */
    var readResult: LookupCatalogReadResult? = null

    /** 使用付款方式的訂單數 */
    var orderCount: PersistenceResult<Int> = PersistenceResult.Success(0)

    /** 新增與刪除項目的結果；`null` 時成功 */
    var catalogResult: PersistenceResult<LookupCatalog>? = null

    /** 改名的結果；`null` 時成功 */
    var renameResult: PersistenceResult<LookupRenameOutcome?>? = null

    /** 更新付款方式的結果；`null` 時成功而且沒有影響訂單 */
    var paymentMethodResult: PersistenceResult<PaymentMethodEditResult?>? = null

    /** 新增與更新費用項目的結果；`null` 時成功而且沒有影響訂單 */
    var feeItemResult: PersistenceResult<FeeItemWriteOutcome>? = null

    /** 更新訂單來源的結果；`null` 時成功 */
    var orderSourceResult: PersistenceResult<OrderSourceWriteOutcome>? = null

    /**
     * 測試指定的結果
     *
     * @return [readResult]，沒有指定時是 [catalog]
     */
    override suspend fun fetchCurrentCatalog(): LookupCatalogReadResult {
        record("fetchCurrentCatalog")
        return readResult ?: LookupCatalogReadResult(catalog, emptyMap())
    }

    /**
     * 測試指定的筆數
     *
     * @param paymentMethod 付款方式的名稱
     * @return [orderCount]
     */
    override suspend fun countOrders(paymentMethod: String): PersistenceResult<Int> {
        record("countOrders", paymentMethod)
        return orderCount
    }

    /**
     * 測試指定的結果
     *
     * @param kind 主檔的種類
     * @param addition 要新增的名稱與分類
     * @return [catalogResult]，沒有指定時成功
     */
    override suspend fun addItem(kind: LookupKind, addition: LookupItemAddition): PersistenceResult<LookupCatalog> {
        record("addItem", kind, addition)
        return writtenCatalog()
    }

    /**
     * 測試指定的結果
     *
     * @param kind 主檔的種類
     * @param name 要刪除的名稱
     * @return [catalogResult]，沒有指定時成功
     */
    override suspend fun removeItem(kind: LookupKind, name: String): PersistenceResult<LookupCatalog> {
        record("removeItem", kind, name)
        return writtenCatalog()
    }

    /**
     * 測試指定的結果
     *
     * @param kind 主檔的種類
     * @param rename 原本的名稱與新名稱
     * @return [renameResult]，沒有指定時成功
     */
    override suspend fun renameItem(
        kind: LookupManagedKind,
        rename: LookupItemRename,
    ): PersistenceResult<LookupRenameOutcome?> {
        record("renameItem", kind, rename)
        return renameResult ?: PersistenceResult.Success(LookupRenameOutcome.Written(catalog))
    }

    /**
     * 測試指定的結果
     *
     * @param base 開啟表單時讀到的付款方式
     * @param newName 新的名稱
     * @param flags 更新後的分類
     * @return [paymentMethodResult]，沒有指定時成功
     */
    override suspend fun applyPaymentMethodEdit(
        base: PaymentMethodInfo,
        newName: String,
        flags: PaymentMethodFlags,
    ): PersistenceResult<PaymentMethodEditResult?> {
        record("applyPaymentMethodEdit", base, newName, flags)
        return paymentMethodResult
            ?: PersistenceResult.Success(PaymentMethodEditResult.Written(catalog, affectedOrders = emptyList()))
    }

    /**
     * 測試指定的結果
     *
     * @param feeItem 要新增的費用項目
     * @return [feeItemResult]，沒有指定時成功
     */
    override suspend fun addFeeItem(feeItem: FeeItemInfo): PersistenceResult<FeeItemWriteOutcome> {
        record("addFeeItem", feeItem)
        return writtenFeeItem()
    }

    /**
     * 測試指定的結果
     *
     * @param name 費用項目的名稱
     * @return [catalogResult]，沒有指定時成功
     */
    override suspend fun removeFeeItem(name: String): PersistenceResult<LookupCatalog> {
        record("removeFeeItem", name)
        return writtenCatalog()
    }

    /**
     * 測試指定的結果
     *
     * @param base 開啟表單時讀到的費用項目
     * @param edited 更新後的內容
     * @param onCollision 撞名時的處理方式
     * @return [feeItemResult]，沒有指定時成功
     */
    override suspend fun updateFeeItem(
        base: FeeItemInfo,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy,
    ): PersistenceResult<FeeItemWriteOutcome> {
        record("updateFeeItem", base, edited, onCollision)
        return writtenFeeItem()
    }

    /**
     * 測試指定的結果
     *
     * @param base 開啟表單時讀到的訂單來源
     * @param edited 更新後的內容
     * @param onCollision 撞名時的處理方式
     * @return [orderSourceResult]，沒有指定時成功
     */
    override suspend fun updateOrderSource(
        base: OrderSourceInfo,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ): PersistenceResult<OrderSourceWriteOutcome> {
        record("updateOrderSource", base, edited, onCollision)
        return orderSourceResult ?: PersistenceResult.Success(OrderSourceWriteOutcome.Written(catalog))
    }

    /**
     * 測試指定的結果
     *
     * @param orderSourceName 訂單來源的名稱
     * @param addition 付款方式的名稱與分類
     * @return [catalogResult]，沒有指定時成功
     */
    override suspend fun addAcceptedPaymentMethod(
        orderSourceName: String,
        addition: LookupItemAddition,
    ): PersistenceResult<LookupCatalog> {
        record("addAcceptedPaymentMethod", orderSourceName, addition)
        return writtenCatalog()
    }

    /**
     * 記下一次呼叫，並等到測試放行
     *
     * @param function 函式名稱
     * @param arguments 依宣告順序的參數
     */
    private suspend fun record(function: String, vararg arguments: Any) {
        calls.add(listOf(function, *arguments))
        beforeReturn()
    }

    /**
     * 新增與刪除項目的結果
     *
     * @return [catalogResult]，沒有指定時成功
     */
    private fun writtenCatalog(): PersistenceResult<LookupCatalog> =
        catalogResult ?: PersistenceResult.Success(catalog)

    /**
     * 新增與更新費用項目的結果
     *
     * @return [feeItemResult]，沒有指定時成功
     */
    private fun writtenFeeItem(): PersistenceResult<FeeItemWriteOutcome> = feeItemResult
        ?: PersistenceResult.Success(FeeItemWriteOutcome.Written(catalog, affectedOrders = emptyList()))
}
