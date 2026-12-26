package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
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
 * 名稱以 Unicode 正規等價比對，回傳的主檔都已依名稱排序。更新既有的主檔時帶呼叫端讀到的內容，
 * 和資料庫目前的內容不同就不寫入，也不新增
 *
 * @property handle 共用資料庫連線的擁有者
 * @property writer 帳本寫入的唯一入口
 * @property collator 名稱在畫面上的排序規則
 */
public class LookupRepository @LedgerAssemblyApi constructor(
    private val handle: DatabaseHandle,
    private val writer: LedgerWriter,
    private val collator: NameCollator,
) : LookupEdits {

    /**
     * 讀取全部主檔；一種讀不出來不影響其他種類
     *
     * @return 讀到的主檔與失敗原因；讀不出來的種類是空清單
     */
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

    /**
     * 讀取全部主檔，排在先前送出的寫入之後
     *
     * @return 讀到的主檔與失敗原因，規則和 [fetchCatalog] 相同
     */
    override suspend fun fetchCurrentCatalog(): LookupCatalogReadResult = writer.readAfterWrites { fetchCatalog() }

    /**
     * 新增主檔項目；名稱是空白時不寫入，已有相同名稱時只有付款方式會更新分類
     *
     * @param kind 主檔的種類
     * @param addition 要新增的名稱 (會去掉頭尾空白) 與付款方式的分類
     * @return 寫入後的主檔
     */
    override suspend fun addItem(kind: LookupKind, addition: LookupItemAddition): PersistenceResult<LookupCatalog> =
        edit(
            LookupWriteBackOperation.AddItem(
                kind = kind.toLedgerLookupKind(),
                itemName = addition.name,
                isCardless = addition.flags.isCardless,
                isBankTransfer = addition.flags.isBankTransfer,
            ),
        ) { it.addItem(kind, addition) }

    /**
     * 刪除主檔項目；訂單保留原本的名稱，付款方式另外從訂單來源移除
     *
     * @param kind 主檔的種類
     * @param name 要刪除的名稱
     * @return 刪除後的主檔
     */
    override suspend fun removeItem(kind: LookupKind, name: String): PersistenceResult<LookupCatalog> =
        edit(LookupWriteBackOperation.RemoveItem(kind.toLedgerLookupKind(), name)) { it.removeItem(kind, name) }

    /**
     * 改名並更新訂單；新名稱已存在時併入它
     *
     * @param kind 主檔的種類
     * @param rename 原本的名稱與新名稱，新名稱會去掉頭尾空白
     * @return 寫入的結果，原本的名稱已不存在時是衝突；新名稱是空白或沒有改變時不寫入，回傳 `null`
     */
    override suspend fun renameItem(
        kind: LookupManagedKind,
        rename: LookupItemRename,
    ): PersistenceResult<LookupRenameOutcome?> {
        val newName = rename.normalizedNewName ?: return PersistenceResult.Success(null)
        val operation =
            LookupWriteBackOperation.RenameItem(kind.toLedgerManagedLookupKind(), rename.oldName, rename.newName)
        return write { editor ->
            when (val outcome = editor.renameItem(kind.lookupKind, rename.oldName, newName)) {
                is LookupRenameOutcome.Written -> LedgerCommit.written(outcome, operation)
                LookupRenameOutcome.Conflict -> LedgerCommit.unchanged(outcome)
            }
        }
    }

    /**
     * 計算使用指定付款方式的訂單數
     *
     * @param paymentMethod 付款方式的名稱
     * @return 使用它的訂單數
     */
    override suspend fun countOrders(paymentMethod: String): PersistenceResult<Int> = handle.read { database ->
        OrderRecords(database).idsReferencing(LookupKind.PAYMENT_METHOD, paymentMethod).size
    }

    /**
     * 更新付款方式的名稱與分類，並套用到使用它的訂單；[newName] 已存在時併入它，分類改用 [flags]
     *
     * @param base 開啟表單時讀到的付款方式；和資料庫目前的內容不同或已不存在時不寫入
     * @param newName 新的名稱，會去掉頭尾空白
     * @param flags 更新後的分類
     * @return 寫入的結果；[newName] 是空白時不寫入，回傳 `null`
     */
    override suspend fun applyPaymentMethodEdit(
        base: PaymentMethodInfo,
        newName: String,
        flags: PaymentMethodFlags,
    ): PersistenceResult<PaymentMethodEditResult?> {
        val name = newName.trimmedWhitespace()
        if (name.isEmpty()) return PersistenceResult.Success(null)
        return write { editor ->
            when (val outcome = editor.editPaymentMethod(base, name, flags)) {
                is PaymentMethodEditResult.Written -> LedgerCommit.written(
                    outcome,
                    LookupWriteBackOperation.ApplyPaymentMethodEdit(
                        originalName = base.name,
                        newName = newName,
                        isCardless = flags.isCardless,
                        isBankTransfer = flags.isBankTransfer,
                    ),
                )
                is PaymentMethodEditResult.Conflict -> LedgerCommit.unchanged(outcome)
            }
        }
    }

    /**
     * 新增費用項目；值不合法或名稱已被使用時拒絕
     *
     * @param feeItem 要新增的費用項目，名稱會去掉頭尾空白
     * @return 寫入的結果；被拒絕時帶原因
     */
    override suspend fun addFeeItem(feeItem: FeeItemInfo): PersistenceResult<FeeItemWriteOutcome> =
        writeValid(feeItem, LookupWriteBackOperation::AddFeeItem) { editor, normalized ->
            editor.addFeeItem(normalized)
        }

    /**
     * 刪除費用項目，並從訂單來源移除；訂單的費用不變
     *
     * @param name 費用項目的名稱
     * @return 刪除後的主檔
     */
    override suspend fun removeFeeItem(name: String): PersistenceResult<LookupCatalog> =
        edit(LookupWriteBackOperation.RemoveFeeItem(name)) { it.removeFeeItem(name) }

    /**
     * 更新費用項目，改名時一起更新訂單來源與訂單的費用
     *
     * @param base 開啟表單時讀到的費用項目；和資料庫目前的內容不同或已不存在時不寫入，也不新增
     * @param edited 更新後的內容，名稱會去掉頭尾空白
     * @param onCollision 新名稱和另一個費用項目撞名時的處理方式
     * @return 寫入的結果；被拒絕時帶原因，衝突時帶目前的內容
     */
    override suspend fun updateFeeItem(
        base: FeeItemInfo,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy,
    ): PersistenceResult<FeeItemWriteOutcome> = writeValid(
        edited,
        makeOperation = {
            LookupWriteBackOperation.UpdateFeeItem(base.name, it, onCollision.toLedgerFeeItemCollision())
        },
    ) { editor, normalized -> editor.updateFeeItem(base, normalized, onCollision) }

    /**
     * 更新訂單來源，改名時一起更新訂單
     *
     * @param base 開啟表單時讀到的訂單來源；和資料庫目前的內容不同或已不存在時不寫入，也不新增
     * @param edited 更新後的內容，名稱會去掉頭尾空白
     * @param onCollision 新名稱和另一個訂單來源撞名時的處理方式
     * @return 寫入的結果；被拒絕時帶原因，衝突時帶目前的內容
     */
    override suspend fun updateOrderSource(
        base: OrderSourceInfo,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ): PersistenceResult<OrderSourceWriteOutcome> {
        val name = edited.name.trimmedWhitespace()
        if (name.isEmpty()) {
            return PersistenceResult.Success(OrderSourceWriteOutcome.Rejected(OrderSourceRejection.EmptyName))
        }
        return write { editor ->
            when (val outcome = editor.updateOrderSource(base, edited.copy(name = name), onCollision)) {
                is OrderSourceWriteOutcome.Written -> LedgerCommit.written(
                    outcome,
                    LookupWriteBackOperation.UpdateOrderSource(
                        originalName = base.name,
                        edited = edited.toRawOrderSource(),
                        onCollision = onCollision.toLedgerOrderSourceCollision(),
                    ),
                )
                is OrderSourceWriteOutcome.Rejected,
                is OrderSourceWriteOutcome.Conflict,
                -> LedgerCommit.unchanged(outcome)
            }
        }
    }

    /**
     * 讓訂單來源接受一個付款方式，兩者不存在時都會新增，已有的付款方式保留原本的分類
     *
     * 付款方式的名稱是空白時不寫入；只有訂單來源的名稱是空白時，仍會新增付款方式
     *
     * @param orderSourceName 訂單來源的名稱，會去掉頭尾空白
     * @param addition 付款方式的名稱 (會去掉頭尾空白) 與分類，分類只用在新增的付款方式
     * @return 寫入後的主檔
     */
    override suspend fun addAcceptedPaymentMethod(
        orderSourceName: String,
        addition: LookupItemAddition,
    ): PersistenceResult<LookupCatalog> = edit(
        LookupWriteBackOperation.AddAcceptedPaymentMethod(
            orderSourceName = orderSourceName,
            paymentMethodName = addition.name,
            isCardless = addition.flags.isCardless,
            isBankTransfer = addition.flags.isBankTransfer,
        ),
    ) { it.addAcceptedPaymentMethod(orderSourceName, addition) }

    /**
     * 在一個交易內執行 [block]，並經過寫入器提交
     *
     * @param T 回傳值的型別
     * @param block 以主檔編輯器執行的寫入
     * @return [block] 的回傳值，或失敗原因
     */
    private suspend fun <T> write(block: (LookupEditor) -> LedgerCommit<T>): PersistenceResult<T> =
        writer.write { handle.commit { database -> block(LookupEditor(database, collator)) } }

    /**
     * 在一個交易內執行 [change]，並讀回主檔
     *
     * @param operation 這筆寫入的寫回操作
     * @param change 以主檔編輯器執行的寫入
     * @return 執行後的主檔
     */
    private suspend fun edit(
        operation: LookupWriteBackOperation,
        change: (LookupEditor) -> Unit,
    ): PersistenceResult<LookupCatalog> = write { editor ->
        change(editor)
        LedgerCommit.written(editor.catalog(), operation)
    }

    /**
     * 去掉名稱的頭尾空白並檢查 [feeItem]，合法時才開始交易
     *
     * @param feeItem 要寫入的費用項目
     * @param makeOperation 以去掉頭尾空白的費用項目建立寫回操作
     * @param change 在交易內執行的寫入，收到的費用項目名稱已去掉頭尾空白
     * @return [change] 的結果；值不合法時是被拒絕
     */
    private suspend fun writeValid(
        feeItem: FeeItemInfo,
        makeOperation: (RawFeeItem) -> LookupWriteBackOperation,
        change: (LookupEditor, FeeItemInfo) -> FeeItemWriteOutcome,
    ): PersistenceResult<FeeItemWriteOutcome> {
        val normalized = feeItem.copy(name = feeItem.name.trimmedWhitespace())
        val violation = normalized.violation()
        if (violation != null) {
            return PersistenceResult.Success(FeeItemWriteOutcome.Rejected(FeeItemRejection.InvalidValue(violation)))
        }
        return write { editor ->
            when (val outcome = change(editor, normalized)) {
                is FeeItemWriteOutcome.Written ->
                    LedgerCommit.written(outcome, makeOperation(normalized.toRawFeeItem()))
                is FeeItemWriteOutcome.Rejected,
                is FeeItemWriteOutcome.Conflict,
                -> LedgerCommit.unchanged(outcome)
            }
        }
    }
}
