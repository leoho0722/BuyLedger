package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.data.records.LookupCatalogReader
import com.leoho.buyledger.shared.data.records.LookupEditor
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.FeeItemRejection
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import com.leoho.buyledger.shared.domain.OrderSourceRejection
import com.leoho.buyledger.shared.domain.violation

/**
 * 主檔的讀寫；每個函式對應 iOS `LookupService` 的同名操作，寫入各是一個交易，連同訂單一起更新
 *
 * 名稱以 Unicode 正規等價比對，回傳的主檔都已依名稱排序
 *
 * @param collator 名稱在畫面上的排序規則
 */
public class LookupRepository(
    private val handle: DatabaseHandle,
    private val collator: NameCollator,
) {

    /** 全部主檔；讀不出來的種類是空清單，並回報原因 */
    public suspend fun fetchCatalog(): LookupCatalogReadResult {
        val result = handle.read { database ->
            val reader = LookupCatalogReader(LookupRecords(database), collator)
            var catalog = LookupCatalog()
            val failures = mutableMapOf<LookupCatalogKind, PersistenceFailure>()
            for (kind in LookupCatalogKind.entries) {
                when (val read = catchingFailure(PersistenceFailure::FetchFailed) { reader.read(kind, catalog) }) {
                    is PersistenceResult.Success -> catalog = read.value
                    is PersistenceResult.Failure -> failures[kind] = read.failure
                }
            }
            LookupCatalogReadResult(catalog, failures)
        }
        return when (result) {
            is PersistenceResult.Success -> result.value
            is PersistenceResult.Failure -> LookupCatalogReadResult(
                catalog = LookupCatalog(),
                failures = LookupCatalogKind.entries.associateWith { result.failure },
            )
        }
    }

    /** 新增主檔項目；名稱是空白時不寫入，已有相同名稱時只有付款方式會更新分類 */
    public suspend fun addItem(kind: LookupKind, addition: LookupItemAddition): PersistenceResult<LookupCatalog> =
        edit { it.addItem(kind, addition) }

    /** 刪除主檔項目；訂單保留原本的名稱，付款方式另外從訂單來源移除 */
    public suspend fun removeItem(kind: LookupKind, name: String): PersistenceResult<LookupCatalog> =
        edit { it.removeItem(kind, name) }

    /**
     * 改名並更新訂單；新名稱已存在時併入它
     *
     * @return 改名後的主檔；新名稱是空白或沒有改變時不寫入，回傳 `null`
     */
    public suspend fun renameItem(
        kind: LookupManagedKind,
        rename: LookupItemRename,
    ): PersistenceResult<LookupCatalog?> {
        val newName = rename.normalizedNewName ?: return PersistenceResult.Success(null)
        return edit { it.renameItem(kind.lookupKind, rename.oldName, newName) }
    }

    /** 使用付款方式 [paymentMethod] 的訂單數 */
    public suspend fun countOrders(paymentMethod: String): PersistenceResult<Int> = handle.read { database ->
        OrderRecords(database).idsReferencing(LookupKind.PAYMENT_METHOD, paymentMethod).size
    }

    /**
     * 更新付款方式的名稱與分類，並套用到使用它的訂單；[newName] 已存在時併入它，分類改用 [flags]
     *
     * @return 更新後的主檔與訂單；[newName] 是空白時不寫入，回傳 `null`
     */
    public suspend fun applyPaymentMethodEdit(
        originalName: String,
        newName: String,
        flags: PaymentMethodFlags,
    ): PersistenceResult<PaymentMethodEditResult?> {
        val name = newName.trimmedWhitespace()
        if (name.isEmpty()) return PersistenceResult.Success(null)
        return handle.write { database ->
            val editor = LookupEditor(database, collator)
            val affectedOrders = editor.editPaymentMethod(originalName, name, flags)
            PaymentMethodEditResult(editor.catalog(), affectedOrders)
        }
    }

    /** 新增費用項目；值不合法或名稱已被使用時拒絕 */
    public suspend fun addFeeItem(feeItem: FeeItemInfo): PersistenceResult<FeeItemWriteOutcome> =
        writeValid(feeItem) { editor, normalized -> editor.addFeeItem(normalized) }

    /** 刪除費用項目，並從訂單來源移除；訂單的費用不變 */
    public suspend fun removeFeeItem(name: String): PersistenceResult<LookupCatalog> =
        edit { it.removeFeeItem(name) }

    /** 更新費用項目，改名時一起更新訂單來源與訂單的費用；[originalName] 不存在時新增 */
    public suspend fun updateFeeItem(
        originalName: String,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy,
    ): PersistenceResult<FeeItemWriteOutcome> =
        writeValid(edited) { editor, normalized -> editor.updateFeeItem(originalName, normalized, onCollision) }

    /** 更新訂單來源，改名時一起更新訂單；[originalName] 不存在時新增 */
    public suspend fun updateOrderSource(
        originalName: String,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ): PersistenceResult<OrderSourceWriteOutcome> {
        val name = edited.name.trimmedWhitespace()
        if (name.isEmpty()) {
            return PersistenceResult.Success(OrderSourceWriteOutcome.Rejected(OrderSourceRejection.EmptyName))
        }
        return handle.write { database ->
            LookupEditor(database, collator).updateOrderSource(originalName, edited.copy(name = name), onCollision)
        }
    }

    /**
     * 讓訂單來源接受一個付款方式，兩者不存在時都會新增，已有的付款方式保留原本的分類
     *
     * 付款方式的名稱是空白時不寫入；只有訂單來源的名稱是空白時，仍會新增付款方式
     */
    public suspend fun addAcceptedPaymentMethod(
        orderSourceName: String,
        addition: LookupItemAddition,
    ): PersistenceResult<LookupCatalog> = edit { it.addAcceptedPaymentMethod(orderSourceName, addition) }

    /** 在一個交易內寫入，並回傳寫入後的主檔 */
    private suspend fun edit(write: (LookupEditor) -> Unit): PersistenceResult<LookupCatalog> =
        handle.write { database ->
            val editor = LookupEditor(database, collator)
            write(editor)
            editor.catalog()
        }

    /** 去掉名稱的頭尾空白並檢查 [feeItem]，合法時才開始交易 */
    private suspend fun writeValid(
        feeItem: FeeItemInfo,
        write: (LookupEditor, FeeItemInfo) -> FeeItemWriteOutcome,
    ): PersistenceResult<FeeItemWriteOutcome> {
        val normalized = feeItem.copy(name = feeItem.name.trimmedWhitespace())
        val violation = normalized.violation()
        if (violation != null) {
            return PersistenceResult.Success(FeeItemWriteOutcome.Rejected(FeeItemRejection.InvalidValue(violation)))
        }
        return handle.write { database -> write(LookupEditor(database, collator), normalized) }
    }
}
